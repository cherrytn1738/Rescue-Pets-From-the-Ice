--[[
LuckConfig: luck's numbers (docs/GAME_DESIGN.md, "Luck"). The rules are LuckRules'.

Luck is a multiplier L = 1 + the sum of every luck bonus the player has, capped at Cap. On a normal block, the chance
of each rarity from FromRarity (Rare) up is multiplied by L; the extra is taken from TakeFrom (Common, then Uncommon)
so the odds still add up to 100%. Luck never touches a Mythic Block's odds (a paid random item with published odds),
a Present Block's roll or the first run's guaranteed Rare.

Sources (each a bonus: 1.0 = +100%):
  LuckyIce     the Lucky Ice pass, forever (MonetizationConfig's pass has Luck = this)
  Potion       the Luck Potion (a developer product, and three advent doors): Bonus while it lasts; each one adds
               Seconds (it never stacks the bonus); its time counts down only while the player is in the game and
               is saved (data.LuckPotion = seconds left), at most MaxSeconds
  ServerLuck   the Server Luck product: Bonus for everyone in the server for Seconds, the buyer announced; another one
               adds Seconds; not saved (it ends with the server)
  PerRank      per rebirth rank (rank 10 = +50%)
  GoldenBook   the Creature Book's Golden page complete (CreatureConfig.Book's Luck)
]]
local LuckConfig = {}

LuckConfig.Cap = 10 -- the multiplier never goes past x10
LuckConfig.FromRarity = "Rare" -- luck multiplies this rarity and every rarer one
LuckConfig.TakeFrom = { "Common", "Uncommon" } -- ...and takes the extra from these, in order

LuckConfig.LuckyIce = 1.0
LuckConfig.Potion = { Bonus = 1.0, Seconds = 15 * 60, MaxSeconds = 24 * 60 * 60 }
LuckConfig.ServerLuck = { Bonus = 1.0, Seconds = 15 * 60 }
LuckConfig.PerRank = 0.05
LuckConfig.GoldenBook = 0.10

-- The order the Luck panel lists the sources in, with each one's picture (UITheme.Icons / ShopIcons key) and name.
LuckConfig.Sources = {
	{ Id = "LuckyIce", Name = "Lucky Ice", Icon = "LuckyIce" },
	{ Id = "Potion", Name = "Luck Potion", Icon = "LuckPotion" },
	{ Id = "ServerLuck", Name = "Server Luck", Icon = "ServerLuck" },
	{ Id = "Rank", Name = "Rebirth rank", Icon = "Rank" },
	{ Id = "GoldenBook", Name = "Golden page", Icon = "Book" },
	{ Id = "Debug", Name = "Debug", Icon = "Luck" },
}

return LuckConfig
