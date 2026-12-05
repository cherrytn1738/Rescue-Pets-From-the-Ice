--[[
VariantConfig: pet variants (docs/GAME_DESIGN.md, "Variants"). The rules are VariantRules'.

Every rescue also rolls a variant (one roll, after the creature). OneIn is its chance without luck (Normal: the rest);
Bonus multiplies that pet's breaking bonus (Golden doubles on top); Tier orders them (0 Normal .. 7 Absolute Zero).
Luck multiplies every non-Normal variant's chance by the full luck multiplier (LuckConfig.Cap), the extra taken from
Normal. Variants roll on every block, Mythic Blocks and Present Blocks included.

  Protected   from this tier up a pet is never removed to make room or by "Delete all below" (like a locked pet)
  Announce    "Server": the whole server is told; "Global": every server (MessagingService)
  Look        the client's look (PetVariants): Colour (the tint), Colours (a shifting cycle), Transparency, Material,
              Sparkle (particles), Halo, Rays, Wisps, Frost (a frost aura on the ground); Sheen (a frost-blue sheen on a
              part-built pet's own colours); GiantShell (the four mesh giants, whose meshes carry their colours in their
              vertices and can't take a sheen: their grey twin, a hair bigger, worn over them as a see-through frost-white
              shell: Colour, Transparency, Material, Grow) and GiantSparkleRate (their sparkles, bigger and more of them)
]]
local VariantConfig = {}

VariantConfig.Variants = {
	{ Id = "Normal", Name = "Normal", Bonus = 1, Tier = 0 },
	{ Id = "Frosted", Name = "Frosted", OneIn = 25, Bonus = 1.5, Tier = 1,
		Look = { Sheen = Color3.fromRGB(150, 205, 255), SheenShare = 0.45, Material = "Ice", Sparkle = Color3.fromRGB(230, 250, 255), SparkleRate = 3,
			GiantShell = { Colour = Color3.fromRGB(230, 247, 255), Transparency = 0.3, Material = "SmoothPlastic", Grow = 0.012 }, GiantSparkleRate = 10 } },
	{ Id = "Crystal", Name = "Crystal", OneIn = 500, Bonus = 2, Tier = 2,
		Look = { Colour = Color3.fromRGB(140, 215, 255), Transparency = 0.35, Material = "Glass", Sparkle = Color3.fromRGB(200, 240, 255), SparkleRate = 4 } },
	{ Id = "Aurora", Name = "Aurora", OneIn = 10000, Bonus = 3, Tier = 3, Announce = "Server",
		Look = { Colours = { Color3.fromRGB(90, 255, 170), Color3.fromRGB(70, 220, 230), Color3.fromRGB(170, 110, 255) }, CycleSeconds = 6,
			Sparkle = Color3.fromRGB(160, 255, 220), SparkleRate = 5 } },
	{ Id = "Prismatic", Name = "Prismatic", OneIn = 250000, Bonus = 5, Tier = 4, Announce = "Server",
		Look = { Rainbow = true, CycleSeconds = 3, Sparkle = Color3.fromRGB(255, 255, 255), SparkleRate = 6 } },
	{ Id = "Celestial", Name = "Celestial", OneIn = 10000000, Bonus = 10, Tier = 5, Announce = "Global",
		Look = { Colour = Color3.fromRGB(40, 70, 190), Stars = Color3.fromRGB(220, 235, 255), SparkleRate = 6, Halo = Color3.fromRGB(150, 190, 255) } },
	{ Id = "Eternal", Name = "Eternal", OneIn = 1000000000, Bonus = 25, Tier = 6, Announce = "Global",
		Look = { Colour = Color3.fromRGB(255, 236, 170), Glow = 0.3, Rays = Color3.fromRGB(255, 225, 140), Sparkle = Color3.fromRGB(255, 245, 210), SparkleRate = 6 } },
	{ Id = "AbsoluteZero", Name = "Absolute Zero", OneIn = 10000000000000, Bonus = 100, Tier = 7, Announce = "Global",
		Look = { Colour = Color3.fromRGB(18, 22, 34), Wisps = Color3.fromRGB(80, 170, 255), Frost = Color3.fromRGB(150, 210, 255), SparkleRate = 8 } },
}

VariantConfig.ProtectedFrom = "Crystal" -- from this variant up a pet is never removed for room
VariantConfig.AnnounceFrom = "Aurora" -- the whole server hears it ("<name> found an AURORA Seal Pup! 1 in 80,000")
VariantConfig.GlobalFrom = "Celestial" -- ...and from here every server
VariantConfig.AnalyticsFrom = "Aurora" -- the custom event VariantRolled (value = the variant's tier)

-- The badge colour on pet cards, the reveal and the banner (a variant's own look colour, or these).
VariantConfig.BadgeColours = {
	Frosted = Color3.fromRGB(225, 245, 255),
	Crystal = Color3.fromRGB(140, 215, 255),
	Aurora = Color3.fromRGB(110, 240, 200),
	Prismatic = Color3.fromRGB(255, 150, 230),
	Celestial = Color3.fromRGB(120, 150, 255),
	Eternal = Color3.fromRGB(255, 220, 120),
	AbsoluteZero = Color3.fromRGB(90, 190, 255),
}

return VariantConfig
