--[[
TitleConfig: pet titles (docs/GAME_DESIGN.md, "Titles"). The rules are TitleRules'.

Every rescued pet also rolls a cosmetic title, after its creature and its variant: "Sleepy Snow Bunny", "Royal Frosted
Seal Pup" (title, variant, creature). A title changes nothing else about the pet: no bonus, no look. It is there so the
reveal's "1 in X" is the real odds of the exact result (creature x variant x title).

Tiers (Tier: 1 Common .. 4 Mythic; Colour: the sticker and the name's tint):
  Common   the everyday titles: they share what the rarer ones leave, equally (each about 1 in 42)
  Rare     each 1 in OneIn
  Epic     each 1 in OneIn
  Mythic   each 1 in OneIn
Luck multiplies every Rare, Epic and Mythic title's chance by the full luck multiplier (like variants), the extra taken
from the Common titles; a Mythic Block, a Present Block and the first run's guaranteed Rare roll without luck. The whole
table adds up to 100%.
No title reuses a rarity, variant or ladder word (tests/Titles.spec.luau checks it).

  ProtectedFrom   from this tier up a pet is never removed to make room or by "Delete all below" (like Crystal and up)
  AnnounceFrom    the whole server hears it (like an Aurora variant), and it climbs the luck ladder by its own odds
  AnalyticsFrom   the custom event TitleRolled (value = the tier)
]]
local TitleConfig = {}

TitleConfig.Tiers = {
	{ Id = "Common", Name = "Common", Tier = 1, Colour = Color3.fromRGB(225, 235, 245) },
	{ Id = "Rare", Name = "Rare", Tier = 2, OneIn = 1000, Colour = Color3.fromRGB(90, 190, 255) },
	{ Id = "Epic", Name = "Epic", Tier = 3, OneIn = 10000, Colour = Color3.fromRGB(200, 120, 255) },
	{ Id = "Mythic", Name = "Mythic", Tier = 4, OneIn = 1000000, Colour = Color3.fromRGB(255, 120, 200), Rainbow = true },
}

-- Ids are saved (Pets[].Title): never rename one.
TitleConfig.Titles = {
	-- Common: everyday, friendly, icy words (42 of them)
	{ Id = "Sleepy", Tier = "Common" }, { Id = "Brave", Tier = "Common" }, { Id = "Fluffy", Tier = "Common" },
	{ Id = "Frosty", Tier = "Common" }, { Id = "Shy", Tier = "Common" }, { Id = "Bouncy", Tier = "Common" },
	{ Id = "Chilly", Tier = "Common" }, { Id = "Snug", Tier = "Common" }, { Id = "Curious", Tier = "Common" },
	{ Id = "Sparkly", Tier = "Common" }, { Id = "Cheerful", Tier = "Common" }, { Id = "Cozy", Tier = "Common" },
	{ Id = "Jolly", Tier = "Common" }, { Id = "Gentle", Tier = "Common" }, { Id = "Happy", Tier = "Common" },
	{ Id = "Playful", Tier = "Common" }, { Id = "Silly", Tier = "Common" }, { Id = "Sneaky", Tier = "Common" },
	{ Id = "Speedy", Tier = "Common" }, { Id = "Tiny", Tier = "Common" }, { Id = "Chubby", Tier = "Common" },
	{ Id = "Fuzzy", Tier = "Common" }, { Id = "Giggly", Tier = "Common" }, { Id = "Grumpy", Tier = "Common" },
	{ Id = "Hungry", Tier = "Common" }, { Id = "Merry", Tier = "Common" }, { Id = "Nimble", Tier = "Common" },
	{ Id = "Plucky", Tier = "Common" }, { Id = "Puffy", Tier = "Common" }, { Id = "Snowy", Tier = "Common" },
	{ Id = "Sunny", Tier = "Common" }, { Id = "Wiggly", Tier = "Common" }, { Id = "Zippy", Tier = "Common" },
	{ Id = "Clever", Tier = "Common" }, { Id = "Dreamy", Tier = "Common" }, { Id = "Breezy", Tier = "Common" },
	{ Id = "Bubbly", Tier = "Common" }, { Id = "Cuddly", Tier = "Common" }, { Id = "Daring", Tier = "Common" },
	{ Id = "Wobbly", Tier = "Common" }, { Id = "Peppy", Tier = "Common" }, { Id = "Toasty", Tier = "Common" },
	-- Rare
	{ Id = "Royal", Tier = "Rare" }, { Id = "Noble", Tier = "Rare" }, { Id = "Heroic", Tier = "Rare" },
	{ Id = "Majestic", Tier = "Rare" }, { Id = "Valiant", Tier = "Rare" }, { Id = "Radiant", Tier = "Rare" },
	-- Epic
	{ Id = "Ancient", Tier = "Epic" }, { Id = "Fabled", Tier = "Epic" }, { Id = "Enchanted", Tier = "Epic" },
	-- Mythic
	{ Id = "Divine", Tier = "Mythic" }, { Id = "Primordial", Tier = "Mythic" },
}

TitleConfig.ProtectedFrom = "Rare"
TitleConfig.AnnounceFrom = "Mythic"
TitleConfig.AnalyticsFrom = "Epic"

return TitleConfig
