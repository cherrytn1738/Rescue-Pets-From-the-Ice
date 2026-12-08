--[[
DailyConfig: the 7-day daily rewards calendar (docs/GAME_DESIGN.md, "Daily rewards"). The rules are DailyRules (pure,
tests/Daily.spec.luau), the server DailyService, the window DailyWindow.client.

One claim per UTC day; a missed day never resets the streak: the next claim is the next day. After day 7 a new week
starts at day 1 (Weeks counts the weeks completed). From the second week on, days 6 and 7 give their Repeat rewards
(the exclusive tools are owned for good by then).

Reward kinds:
  Crystals      Minutes of the player's own crystal income (Economy.SteadyIncome: without rushes), at least
                MinimumPerSecond crystals a second (a brand-new player's 5 minutes still pays)
  LuckPotion    Minutes of Luck Potion (LuckService.AddPotion)
  CometPower    Minutes of Comet Power (IceCometService.GivePower)
  ExclusiveTool an exclusive tool (UpgradeConfig.ExclusiveTools: Id), kept forever
  MythicBlock   Count free Mythic Blocks (they wait in the save like bought ones: MythicBlocks)
Each day's window tile: Title (short bold words; Short, if given, on a phone's narrow tiles), Picture (a UITheme.Icons key), Style (the tile's look: Plain,
Frost for the Twinblade's icy cyan-white, Aurora for the tall shifting day-7 tile), Tag ("Limited!"), Name (big
outlined text at the bottom of the tall tile), Badge (a second reward's small picture on the corner of the main one).
]]
local DailyConfig = {}

DailyConfig.Days = {
	{ Rewards = { { Kind = "Crystals", Minutes = 5 } }, Title = "5 MIN CRYSTALS", Short = "5 MIN", Picture = "CrystalPile" },
	{ Rewards = { { Kind = "LuckPotion", Minutes = 15 } }, Title = "15 MIN LUCK", Picture = "LuckPotionCut" },
	{ Rewards = { { Kind = "Crystals", Minutes = 15 } }, Title = "15 MIN CRYSTALS", Short = "15 MIN", Picture = "CrystalPile" },
	{ Rewards = { { Kind = "CometPower", Minutes = 10 } }, Title = "COMET POWER", Picture = "IceComet" },
	{ Rewards = { { Kind = "Crystals", Minutes = 30 }, { Kind = "LuckPotion", Minutes = 15 } }, Title = "30 MIN CRYSTALS + LUCK", Short = "30 MIN + LUCK", Picture = "CrystalPile",
		Badge = "LuckPotionCut" },
	{
		Rewards = { { Kind = "ExclusiveTool", Id = "FrostfangTwinblade" } },
		Title = "FROSTFANG TWINBLADE", Short = "TWINBLADE", Picture = "DailyTwinblade", Style = "Frost",
		Repeat = { Rewards = { { Kind = "MythicBlock", Count = 1 }, { Kind = "LuckPotion", Minutes = 30 } }, Title = "MYTHIC BLOCK + 30 MIN LUCK",
			Short = "MYTHIC + LUCK", Picture = "MythicBlock", Badge = "LuckPotionCut" },
	},
	{
		Rewards = { { Kind = "ExclusiveTool", Id = "AuroraScythe" }, { Kind = "MythicBlock", Count = 1 } },
		Title = "AURORA SCYTHE + MYTHIC BLOCK", Picture = "DailyScythe", Style = "Aurora", Tag = "Limited!", Name = "AURORA SCYTHE",
		Repeat = { Rewards = { { Kind = "MythicBlock", Count = 3 } }, Title = "MYTHIC BLOCK x3", Picture = "MythicBlock3", Name = "MYTHIC BLOCK x3" },
	},
}

DailyConfig.MinimumPerSecond = 4 -- crystal rewards pay at least this income (crystals a second)
DailyConfig.DaySeconds = 86400 -- a UTC day

return DailyConfig
