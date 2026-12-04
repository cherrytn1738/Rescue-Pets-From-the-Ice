--[[
CreatureConfig: the rarities, the 22 launch creatures, pet rules and the Creature Book
(docs/GAME_DESIGN.md, "Pets", "Creature roster" and "The Creature Book"). Starting values for the
economy simulation.

 * Rarities[n]: Id, Bonus (breaking bonus while equipped: every hit does that much more damage; 0.10 = +10%), Glow (seen through the ice;
   "None" = only a dark silhouette), Announce (the whole server is told when such a block arrives), PetScale (a
   following pet's size: Pets.BaseSize times this; a Golden pet keeps its size).
 * Creatures[n]: Id (saved: never rename one), Name, Rarity, FirstLayer (the first LayerConfig layer it
   appears in; it keeps appearing in every deeper layer), Look (the doc's description), ModelId (the big
   Legendary and Mythic pets: their voxel mesh, uploaded as group 921449746 and built into
   ServerStorage.PetTemplates by tools/studio/build_pet_templates.luau; nil = a part-built pet from
   ReplicatedStorage.Pets.Models).
 * HolidayCreatures: the event creatures (EventConfig: Christmas's Present Blocks), with the same fields plus
   Holiday (the event). They are real pets (owned forever, equipped, made Golden like any other) but never roll
   in a normal block (PoolForLayer, RollMythicBlock and the Book's pages list Creatures only); Get finds them.
 * HolidayBook: the Book's Holiday tab (its own, outside the main Book's % and pages): every holiday creature
   rescued gives PickSkin, kept forever.
 * Book: the Creature Book's page rewards. Pages are kept through rebirths.
 * FirstRunGuarantee: the first run's guaranteed Rare (or better).
 * Checked against the design doc by tests/CreatureConfig.spec.luau.
]]
local CreatureConfig = {}

CreatureConfig.Rarities = {
	{ Id = "Common", Bonus = 0.05, Glow = "None", Announce = false, PetScale = 1 },
	{ Id = "Uncommon", Bonus = 0.12, Glow = "SoftGreen", Announce = false, PetScale = 1.15 },
	{ Id = "Rare", Bonus = 0.20, Glow = "SoftBlue", Announce = false, PetScale = 1.35 },
	{ Id = "Epic", Bonus = 0.75, Glow = "Purple", Announce = false, PetScale = 1.7 },
	{ Id = "Legendary", Bonus = 2.00, Glow = "PulsingAmber", Announce = true, PetScale = 3.6 },
	{ Id = "Mythic", Bonus = 4.00, Glow = "ShiftingRainbow", Announce = true, PetScale = 5.0 },
}

CreatureConfig.Creatures = {
	{ Id = "SnowBunny", Name = "Snow Bunny", Rarity = "Common", FirstLayer = 1, Look = "Round white bunny with fluffy earmuff ears", ModelId = nil },
	{ Id = "PenguinChick", Name = "Penguin Chick", Rarity = "Common", FirstLayer = 1, Look = "Grey fluffball with a tiny orange beak", ModelId = nil },
	{ Id = "FrostMouse", Name = "Frost Mouse", Rarity = "Common", FirstLayer = 1, Look = "Pale blue mouse with an icicle tail", ModelId = nil },
	{ Id = "PuffinPal", Name = "Puffin Pal", Rarity = "Common", FirstLayer = 1, Look = "Puffin with a frosty striped beak", ModelId = nil },
	{ Id = "ArcticFoxKit", Name = "Arctic Fox Kit", Rarity = "Uncommon", FirstLayer = 1, Look = "White fox cub with a blue tail tip", ModelId = nil },
	{ Id = "SealPup", Name = "Seal Pup", Rarity = "Uncommon", FirstLayer = 1, Look = "Round white pup with big dark eyes", ModelId = nil },
	{ Id = "SnowyOwlet", Name = "Snowy Owlet", Rarity = "Uncommon", FirstLayer = 1, Look = "Big-eyed owl chick with frosted feathers", ModelId = nil },
	{ Id = "IceHedgehog", Name = "Ice Hedgehog", Rarity = "Uncommon", FirstLayer = 1, Look = "Hedgehog whose spikes are icicles", ModelId = nil },
	{ Id = "PolarBearCub", Name = "Polar Bear Cub", Rarity = "Rare", FirstLayer = 2, Look = "Chubby cub wearing a scarf", ModelId = nil },
	{ Id = "GlacierOtter", Name = "Glacier Otter", Rarity = "Rare", FirstLayer = 2, Look = "Otter floating on its back, holding a snowflake", ModelId = nil },
	{ Id = "NarwhalCalf", Name = "Narwhal Calf", Rarity = "Rare", FirstLayer = 2, Look = "Round baby narwhal with a swirly ice horn that floats along", ModelId = nil },
	{ Id = "FrostTurtle", Name = "Frost Turtle", Rarity = "Rare", FirstLayer = 3, Look = "Turtle with a shell of ice crystals", ModelId = nil },
	{ Id = "SnowLeopardCub", Name = "Snow Leopard Cub", Rarity = "Rare", FirstLayer = 3, Look = "Fluffy spotted cub with a big curly tail", ModelId = nil },
	{ Id = "MiniYeti", Name = "Mini Yeti", Rarity = "Epic", FirstLayer = 3, Look = "Small shaggy yeti with a big grin", ModelId = nil },
	{ Id = "CrystalStag", Name = "Crystal Stag", Rarity = "Epic", FirstLayer = 3, Look = "Fawn with glowing crystal antlers", ModelId = nil },
	{ Id = "MammothCalf", Name = "Woolly Mammoth Calf", Rarity = "Epic", FirstLayer = 3, Look = "Shaggy baby mammoth with icy tusks and a snowflake mark on its forehead", ModelId = nil },
	{ Id = "IceWolfPup", Name = "Ice Wolf Pup", Rarity = "Epic", FirstLayer = 4, Look = "Silver wolf pup with glowing blue eyes", ModelId = nil },
	{ Id = "FrostGriffin", Name = "Frost Griffin", Rarity = "Epic", FirstLayer = 4, Look = "Half snowy owl, half lion cub, with crystal-tipped wings", ModelId = nil },
	{ Id = "FrostDragonHatchling", Name = "Frost Wyrm", Rarity = "Legendary", FirstLayer = 4, Look = "Full-grown armoured ice dragon with huge crystal-membrane wings, frost horns and glowing blue eyes", ModelId = 136220296425996 },
	{ Id = "SnowPhoenix", Name = "Blizzard Phoenix", Rarity = "Legendary", FirstLayer = 5, Look = "Huge bird of icy flame with spread wings of layered feathers and a long blazing tail", ModelId = 94357158214399 },
	{ Id = "AuroraFox", Name = "Aurora Kitsune", Rarity = "Mythic", FirstLayer = 5, Look = "Snow-white nine-tailed spirit fox, its fluffy tails sweeping up and back in northern-lights green, teal and purple to glowing white tips, soft aurora markings, a glowing crest", ModelId = 133656640115741 },
	{ Id = "SpiritWhale", Name = "Glacier Titan", Rarity = "Mythic", FirstLayer = 5, Look = "Towering ice golem with crystal shoulders, a glowing core and heavy fists", ModelId = 120536117504752 },
}

-- Holiday creatures (docs/GAME_DESIGN.md, "Christmas event"): only ever inside a Present Block, from FirstLayer on.
CreatureConfig.HolidayCreatures = {
	{ Id = "GingerbreadPenguin", Name = "Gingerbread Penguin", Rarity = "Rare", FirstLayer = 1, Holiday = "Christmas", Look = "Penguin made of gingerbread with white icing details, gumdrop buttons and a candy-cane striped scarf", ModelId = nil },
	{ Id = "JingleReindeer", Name = "Jingle Reindeer", Rarity = "Epic", FirstLayer = 3, Holiday = "Christmas", Look = "Reindeer fawn with a golden jingle-bell collar and tiny fairy lights wound round its antlers", ModelId = nil,
		-- its fairy lights (the glowing palette keys): dimmer by day, like the decorations' bulbs (ChristmasLights.client)
		DayDim = { LW = true, LR = true, LG = true, LY = true, LB = true } },
}

-- The Book's Holiday tab: rescue every holiday creature for a candy-cane skin on whatever tool you hold (kept forever;
-- PickService; the Golden page's golden skin, when both are earned, is the one shown).
CreatureConfig.HolidayBook = { Page = "Holiday", PickSkin = "CandyCane" }

CreatureConfig.Pets = {
	BaseSize = 3, -- studs: a following Common pet's height (or length); every rarity scales it by its PetScale
	InventorySize = 50,
	-- a full inventory never loses a new pet (PetRules.Admit): the weakest pet that isn't locked, equipped or Golden, of
	-- the same rarity or lower, makes room; when none can, the new pet still joins, up to OverLimit pets over
	-- InventorySize
	OverLimit = 5,
	WarnAt = 45, -- from this many pets, a "!" on PETS and the count in amber in the Pets window
	BaseEquipSlots = 1, -- more from rebirth ranks (RebirthConfig) and two passes
	MaxEquipSlots = 7,
	GoldenCombineCount = 5, -- 5 of the same pet combine into a Golden one
	GoldenBonusMultiplier = 2, -- a Golden pet has double the bonus
	AutoEquipAfterRescues = 3, -- auto-equip also starts at this many rescues, even with the tutorial unfinished
}

-- The first run's guaranteed Rare: while Rebirths = 0 and no creature of Rarity or better has been
-- rescued yet, the block for rescue number ByRescue (and any after it, until one is rescued) holds at
-- least that rarity. Rares first appear in Blue Ice (level 11), so it lands on rescue 11 or 12.
CreatureConfig.FirstRunGuarantee = {
	Rarity = "Rare",
	ByRescue = 12,
}

-- Creature Book page rewards (permanent). BreakingBonus 0.05 = +5% breaking (every hit does 5% more damage).
CreatureConfig.Book = {
	{ Page = "Common", Count = 4, BreakingBonus = 0.03 },
	{ Page = "Uncommon", Count = 4, BreakingBonus = 0.03 },
	{ Page = "Rare", Count = 5, BreakingBonus = 0.10 },
	{ Page = "Epic", Count = 5, BreakingBonus = 0.12, NameTagBorder = "Frosty" },
	{ Page = "Legendary", Count = 2, BreakingBonus = 0.15, NameTagBorder = "Golden" },
	{ Page = "Mythic", Count = 2, Trail = "Aurora" },
	{ Page = "Golden", Count = 22, Title = "Ice Keeper", PickSkin = "Golden", Luck = 0.10 }, -- a Golden version of every creature (Luck: LuckConfig.GoldenBook)
}

-- A Book page's reward in words ("+5% breaking", "+12% breaking and a frosty name-tag border").
function CreatureConfig.BookRewardText(page): string
	local parts = {}
	if page.BreakingBonus then
		table.insert(parts, `+{math.floor(page.BreakingBonus * 100 + 0.5)}% breaking`)
	end
	if page.NameTagBorder then
		table.insert(parts, `a {string.lower(page.NameTagBorder)} name-tag border`)
	end
	if page.Trail then
		table.insert(parts, `an {string.lower(page.Trail)} trail`)
	end
	if page.Title then
		table.insert(parts, `the title "{page.Title}"`)
	end
	if page.PickSkin then
		table.insert(parts, `a {string.lower(page.PickSkin)} ice pick skin`)
	end
	if page.Luck then
		table.insert(parts, `+{math.floor(page.Luck * 100 + 0.5)}% luck`)
	end
	return table.concat(parts, " and ")
end

local byId, rarityById = {}, {}
for _, list in { CreatureConfig.Creatures, CreatureConfig.HolidayCreatures } do
	for _, creature in list do
		assert(byId[creature.Id] == nil, "duplicate creature id " .. creature.Id)
		byId[creature.Id] = creature
	end
end
for _, rarity in CreatureConfig.Rarities do
	rarityById[rarity.Id] = rarity
end

-- Any creature, holiday ones included.
function CreatureConfig.Get(id: string)
	return byId[id]
end

function CreatureConfig.IsHoliday(id: string): boolean
	local creature = byId[id]
	return creature ~= nil and creature.Holiday ~= nil
end

-- The Holiday tab: whether every holiday creature has been rescued (bookSeen: the save's BookSeen).
function CreatureConfig.HolidayBookComplete(bookSeen): boolean
	if type(bookSeen) ~= "table" then
		return false
	end
	for _, creature in CreatureConfig.HolidayCreatures do
		if (bookSeen[creature.Id] or 0) <= 0 then
			return false
		end
	end
	return true
end

function CreatureConfig.GetRarity(id: string)
	return rarityById[id]
end

-- A following pet's size in studs (its height, or its length for a long one): BaseSize x its rarity's PetScale.
function CreatureConfig.PetSize(id: string): number
	local creature = byId[id]
	local rarity = creature and rarityById[creature.Rarity]
	return CreatureConfig.Pets.BaseSize * (rarity and rarity.PetScale or 1)
end

-- The creatures a block in layer `layerNumber` can hold: every creature whose first layer is at or
-- above it.
function CreatureConfig.PoolForLayer(layerNumber: number)
	local pool = {}
	for _, creature in CreatureConfig.Creatures do
		if creature.FirstLayer <= layerNumber then
			table.insert(pool, creature)
		end
	end
	return pool
end

return CreatureConfig
