-- Every colour, size, asset and timing the game's UI uses (UIKit builds everything from these). The
-- look is the roblox-ui-style skill's "showcase" style recoloured for the ice: one rounded bold font,
-- dark navy outlines on everything, glacier-blue gradient windows with a faint checker, frosty white
-- rims, chunky studded buttons whose colour says what they do. Recolour here only.
--
-- Assets: only images checked to be public library assets are listed (the checker and the Robux
-- icon). This game's own pictures (HUD icons, shop pictures, picture sheets) start empty: add each id
-- once it is uploaded to the group (tools/upload_models.py). Code that reads these tables works with
-- them empty (text instead of an icon, no corner picture).
local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end
local WHITE = Color3.new(1, 1, 1)

local UITheme = {}

UITheme.Font = Enum.Font.FredokaOne

UITheme.Colors = {
	Outline = rgb(12, 20, 36), -- the thick outline on every window, card, button and label (dark navy)
	CaptionOutline = rgb(10, 26, 44), -- button captions
	Text = WHITE,
	Muted = rgb(214, 236, 255), -- detail lines (pale ice white)
	Gold = rgb(255, 214, 64), -- key values and good news
	Error = rgb(255, 84, 104), -- errors and refusals
	Good = rgb(130, 255, 200), -- owned, done, success (mint)
	Accent = rgb(110, 230, 255), -- a neutral highlight (glacier cyan)
	Card = rgb(28, 52, 84), -- a dark recessed card on a window (deep ice slate)
	CardRim = rgb(110, 160, 210), -- that card's inner rim
	Selected = rgb(190, 240, 255), -- the rim of a selected card or row (bright frost)
	Well = rgb(12, 26, 46), -- the dark area that holds a window's list
	Silhouette = rgb(8, 14, 26), -- an undiscovered item
	Field = rgb(14, 30, 52), -- text boxes
	Placeholder = rgb(130, 160, 195), -- a text box's placeholder
	Scrim = rgb(4, 12, 24),
}

-- Window themes: the window's gradient, its faint checker tint, the title's gradient end colour.
UITheme.Windows = {
	-- Normal menus: glacier blue.
	Ice = { top = rgb(120, 205, 255), bottom = rgb(36, 110, 200), checker = rgb(10, 40, 90), title = rgb(215, 245, 255) },
	-- The dark one colour cards sit on.
	Polar = { top = rgb(40, 70, 110), bottom = rgb(16, 32, 58), checker = rgb(0, 0, 0), title = rgb(180, 235, 255) },
	-- The showcase window (ShowcaseKit): a deep ice-blue, see-through panel with a thick dark border and
	-- a pure white title, so bright colour cards stand out on it.
	Showcase = { top = rgb(46, 78, 118), bottom = rgb(18, 36, 64), checker = rgb(0, 10, 30), title = WHITE, transparency = 0.16, outline = 6 },
}

-- Button kinds by meaning. Keep the meanings when you recolour.
UITheme.Buttons = {
	Go = { rgb(100, 235, 190), rgb(20, 165, 140) }, -- available action: go, equip, confirm, redeem (glacier green)
	Buy = { rgb(140, 255, 160), rgb(30, 185, 110) }, -- purchase and claim (cool green)
	Done = { rgb(170, 186, 204), rgb(112, 128, 150) }, -- equipped, selected elsewhere, disabled, unselected tab
	Locked = { rgb(255, 90, 110), rgb(210, 30, 60) }, -- locked, destructive
	Neutral = { rgb(90, 190, 255), rgb(30, 110, 230) }, -- neutral actions, the selected tab
	Gift = { rgb(180, 140, 255), rgb(122, 84, 230) }, -- gifting, codes
	Gold = { rgb(255, 226, 100), rgb(230, 160, 30) }, -- owned / maxed
	Close = { rgb(255, 76, 96), rgb(215, 20, 50) }, -- the window close button
	Frost = { rgb(230, 244, 255), rgb(150, 190, 225) }, -- quiet HUD buttons (settings)
	Shatter = { rgb(255, 128, 64), rgb(222, 38, 32) }, -- Shatter Now: hot orange-red (with a gold rim)
}

-- Colour card palettes (the Robux shop and other colour cards): face gradient, lighter inner rim,
-- name tint.
UITheme.CardPalettes = {
	Ice = { top = rgb(205, 238, 255), bottom = rgb(100, 170, 230), rim = WHITE, name = WHITE },
	Glacier = { top = rgb(80, 225, 255), bottom = rgb(20, 120, 200), rim = rgb(190, 245, 255), name = rgb(230, 252, 255) },
	Aurora = { top = rgb(60, 230, 190), bottom = rgb(40, 60, 160), rim = rgb(170, 255, 235), name = rgb(220, 255, 245) },
	Green = { top = rgb(110, 225, 120), bottom = rgb(25, 140, 90), rim = rgb(190, 255, 190), name = rgb(235, 255, 225) },
	Teal = { top = rgb(50, 215, 200), bottom = rgb(15, 115, 135), rim = rgb(170, 255, 240), name = rgb(225, 255, 250) },
	Blue = { top = rgb(80, 175, 255), bottom = rgb(28, 78, 215), rim = rgb(175, 220, 255), name = rgb(225, 245, 255) },
	Purple = { top = rgb(165, 120, 255), bottom = rgb(80, 45, 195), rim = rgb(215, 195, 255), name = rgb(245, 235, 255) },
	Pink = { top = rgb(255, 130, 210), bottom = rgb(195, 45, 150), rim = rgb(255, 205, 240), name = rgb(255, 235, 250) },
	Gold = { top = rgb(255, 210, 60), bottom = rgb(230, 135, 20), rim = rgb(255, 240, 165), name = rgb(255, 252, 215) },
	Orange = { top = rgb(255, 155, 50), bottom = rgb(205, 60, 25), rim = rgb(255, 212, 145), name = rgb(255, 240, 195) },
	Crimson = { top = rgb(240, 65, 95), bottom = rgb(145, 15, 50), rim = rgb(255, 165, 180), name = rgb(255, 228, 232) },
	Pine = { top = rgb(60, 200, 110), bottom = rgb(15, 110, 60), rim = rgb(175, 245, 195), name = rgb(230, 255, 235) }, -- (ADVENT: its red present stands out)
	Slate = { top = rgb(150, 168, 195), bottom = rgb(78, 92, 120), rim = rgb(215, 228, 245), name = rgb(240, 246, 255) },
	Locked = { top = rgb(66, 76, 96), bottom = rgb(36, 42, 58), rim = rgb(118, 130, 156), name = rgb(196, 206, 224) },
}

-- The Pets window's cards: each in its pet's rarity colour (the hue of IceLooks.RarityColors, the Book's tabs and the
-- rarity labels), a bright gradient lighter at the top, with the HUD tiles' checker and outline. Most pets are white or
-- icy, so every gradient is deep enough for white to stand out (at least 2.3:1 at its top, 3.5:1 in the middle, where
-- the pet stands; the plain Common, Uncommon and Legendary colours gave white under 1.7:1). Registered as card palettes
-- "Rarity<Id>" below.
UITheme.PetCard = {
	Rarities = {
		Common = { top = rgb(126, 150, 190), bottom = rgb(56, 74, 112), rim = rgb(196, 212, 238), name = WHITE },
		Uncommon = { top = rgb(70, 185, 100), bottom = rgb(18, 105, 58), rim = rgb(170, 245, 185), name = WHITE },
		Rare = { top = rgb(62, 145, 240), bottom = rgb(22, 62, 175), rim = rgb(170, 215, 255), name = WHITE },
		Epic = { top = rgb(155, 85, 235), bottom = rgb(78, 32, 160), rim = rgb(215, 185, 255), name = WHITE },
		Legendary = { top = rgb(235, 150, 30), bottom = rgb(170, 78, 10), rim = rgb(255, 215, 140), name = WHITE },
		Mythic = { top = rgb(232, 88, 180), bottom = rgb(138, 24, 110), rim = rgb(255, 190, 230), name = WHITE },
	},
	Checker = 26, -- (the HUD tiles' faint checker: UITheme.Hud.Tile Checker and CheckerFade)
	CheckerFade = { 0.88, 0.94 },
	Name = WHITE, -- the pet's name, and its bonus in gold, each with a heavy outline
	Bonus = rgb(255, 226, 122),
	TextOutline = 3,
	GoldenRim = rgb(255, 214, 64), -- a Golden pet's card: its rarity's colour inside a gold rim
	Selected = { Outline = WHITE, Thickness = 7, Grow = 0.03 }, -- the picked card: a thick white outline, 6% bigger
}
for id, palette in UITheme.PetCard.Rarities do
	UITheme.CardPalettes["Rarity" .. id] = palette
end

-- Progress bars: an ice-blue fill in a dark recessed trough.
UITheme.Progress = { trough = rgb(10, 26, 48), top = rgb(150, 240, 255), bottom = rgb(40, 150, 240), bevel = rgb(16, 80, 160) }

-- Public library images (the same ids as the roblox-ui-style skill's Theme).
UITheme.Assets = {
	Checker = "rbxassetid://385956923", -- faint checkerboard (tinted and faded in use)
	Robux = "rbxassetid://11560341132", -- white Robux icon (Creator Store)
}

-- The icon set (UIKit.Icon / UIKit.IconImage, keyed by name). Rendered from the game's own models by
-- tools/icons/compose_icons.py --ui (store-assets/ui-icons/, original, made for this game), uploaded as
-- group 921449746 (store-assets/ui-icons/upload_manifest.json). A missing key shows as text instead.
UITheme.Icons = {
	-- the HUD menu
	Build = "rbxassetid://85794462682522",
	Upgrades = "rbxassetid://98369261128948",
	Pets = "rbxassetid://119156189567977",
	Book = "rbxassetid://130307156552089",
	-- (the rebirth everywhere: two chunky glossy arrows chasing round a ring, red and white; compose_icons.py --ui Rebirth)
	Rebirth = "rbxassetid://83649304607840",
	Home = "rbxassetid://77155447367974",
	Shop = "rbxassetid://120557887995853",
	Codes = "rbxassetid://131827593577086",
	Advent = "rbxassetid://79480266559994", -- the Christmas advent calendar's menu button (a red present)
	Gift = "rbxassetid://79480266559994", -- the same present: the badge beside a guaranteed reveal's "Guaranteed!"
	Settings = "rbxassetid://112847881140606", -- the HUD's round settings button (a pale steel gear; compose_icons.py --ui Settings)
	-- the Settings window's rows and switches (flat 2D drawings, compose_icons.py --ui: flat_Music ... flat_SantaHat)
	Music = "rbxassetid://133479313742190",
	Sound = "rbxassetid://87482060586514",
	Effects = "rbxassetid://108072973877902",
	AutoEquip = "rbxassetid://136076630301077",
	DayNight = "rbxassetid://136370779275662",
	SantaHat = "rbxassetid://99743931826502",
	-- (flat 2D drawings, compose_icons.py --ui: flat_Padlock ... flat_Bin)
	Padlock = "rbxassetid://135817944091898", -- a locked pet's card (Pets window)
	FrostLock = "rbxassetid://121425730146026", -- an Advent door not open yet ("frosted shut")
	Megaphone = "rbxassetid://86684922446216", -- an admin's announcement (ServerNotices)
	Bin = "rbxassetid://133391042649735", -- the Pets window's "Delete all below" choices
	-- the Build window (each building's tier-1 station)
	Building_ChiselMill = "rbxassetid://99961407371116",
	Building_FlamethrowerTurret = "rbxassetid://97345125768912",
	Building_HeatLamp = "rbxassetid://118767728936322",
	Building_IceDrill = "rbxassetid://78775902196885",
	Building_IcePickPost = "rbxassetid://116570461396234",
	Building_LavaPump = "rbxassetid://100257002467306",
	Building_SunMirrorTower = "rbxassetid://132354686137893",
	Building_WreckingCrane = "rbxassetid://110047670337897",
	-- each building's tiers 2-5 (the Build card: the owned tier, and the next tier as a glowing silhouette)
	Building_ChiselMill_T2 = "rbxassetid://123805625203255",
	Building_ChiselMill_T3 = "rbxassetid://82145417548394",
	Building_ChiselMill_T4 = "rbxassetid://114734391337323",
	Building_ChiselMill_T5 = "rbxassetid://121757475782332",
	Building_FlamethrowerTurret_T2 = "rbxassetid://74898792262147",
	Building_FlamethrowerTurret_T3 = "rbxassetid://111178632253551",
	Building_FlamethrowerTurret_T4 = "rbxassetid://106154158514178",
	Building_FlamethrowerTurret_T5 = "rbxassetid://86749104596274",
	Building_HeatLamp_T2 = "rbxassetid://126922919736055",
	Building_HeatLamp_T3 = "rbxassetid://73699825169186",
	Building_HeatLamp_T4 = "rbxassetid://94952160725179",
	Building_HeatLamp_T5 = "rbxassetid://133176833394111",
	Building_IceDrill_T2 = "rbxassetid://129756731849704",
	Building_IceDrill_T3 = "rbxassetid://124712411772311",
	Building_IceDrill_T4 = "rbxassetid://76591850011963",
	Building_IceDrill_T5 = "rbxassetid://82746369699631",
	Building_IcePickPost_T2 = "rbxassetid://105813553134661",
	Building_IcePickPost_T3 = "rbxassetid://83767008785985",
	Building_IcePickPost_T4 = "rbxassetid://114936191892289",
	Building_IcePickPost_T5 = "rbxassetid://84876401913116",
	Building_LavaPump_T2 = "rbxassetid://107479018250065",
	Building_LavaPump_T3 = "rbxassetid://71658700356728",
	Building_LavaPump_T4 = "rbxassetid://98014828943074",
	Building_LavaPump_T5 = "rbxassetid://140592509418709",
	Building_SunMirrorTower_T2 = "rbxassetid://99444397735616",
	Building_SunMirrorTower_T3 = "rbxassetid://117367121616857",
	Building_SunMirrorTower_T4 = "rbxassetid://138597292323683",
	Building_SunMirrorTower_T5 = "rbxassetid://135664920061297",
	Building_WreckingCrane_T2 = "rbxassetid://96126538819088",
	Building_WreckingCrane_T3 = "rbxassetid://97736591058019",
	Building_WreckingCrane_T4 = "rbxassetid://125910028480293",
	Building_WreckingCrane_T5 = "rbxassetid://136039935288403",
	-- the Upgrades window (a building upgrade is its building's icon with UpgradeBadge on it)
	-- the 18 tools (tools/icons: compose_icons.py --ui --render Tool1 ... Tool18)
	Tool1 = "rbxassetid://140016896062490",
	Tool2 = "rbxassetid://134940316739730",
	Tool3 = "rbxassetid://120150379016680",
	Tool4 = "rbxassetid://132206226241696",
	Tool5 = "rbxassetid://130351360693714",
	Tool6 = "rbxassetid://80732689087930",
	Tool7 = "rbxassetid://76581672360450",
	Tool8 = "rbxassetid://100843288057155",
	Tool9 = "rbxassetid://114315656110537",
	Tool10 = "rbxassetid://126780537483123",
	Tool11 = "rbxassetid://75195371366082",
	Tool12 = "rbxassetid://75339182403110",
	Tool13 = "rbxassetid://78239260041980",
	Tool14 = "rbxassetid://96490196170812",
	Tool15 = "rbxassetid://138682543233207",
	Tool16 = "rbxassetid://133148982566699",
	Tool17 = "rbxassetid://125498810891838",
	Tool18 = "rbxassetid://124920086998466",
	-- the exclusive tools (the daily calendar's: look tiers 19, 20), and their big pictures for the calendar's tiles
	Tool19 = "rbxassetid://109881355093669",
	Tool20 = "rbxassetid://128168062767654",
	DailyTwinblade = "rbxassetid://121966157626282", -- (outlined, cyan glow: it read pale on the frost tile)
	LuckPotionCut = "rbxassetid://75033170381889", -- (the Luck Potion bottle alone, for the tiles: the shop icon has a box and words)
	DailyScythe = "rbxassetid://98944623551767",
	-- the friend boost, invites and the daily calendar (compose_icons.py --ui Friends Invite Calendar Daily: 2D)
	Friends = "rbxassetid://132468623116218",
	Invite = "rbxassetid://132235729111083",
	Calendar = "rbxassetid://132747792066895",
	Daily = "rbxassetid://122794878468547",
	FrostTouch = "rbxassetid://83885185754286",
	BiggerBurst = "rbxassetid://101644423518291",
	CrystalYield = "rbxassetid://87468174560263",
	FastSled = "rbxassetid://76695650631595",
	UpgradeBadge = "rbxassetid://99395304409533",
	-- the gamepad selection rim (UIKit.SelectionRim): a white rounded ring, 64 px, 6 px thick, 16 px corners
	-- (store-assets/ui-icons/SelectionRing.png)
	SelectionRing = "rbxassetid://115434156904091",
	-- the Rebirth and Welcome Back screens (tools/icons: compose_icons.py --ui ...)
	RebirthBadge = "rbxassetid://107294862129002", -- (retired: the Rebirth window now wears Rebirth)
	FrostCore = "rbxassetid://137088251726546",
	Rank0 = "rbxassetid://111241988585148",
	Rank1 = "rbxassetid://117570550955391",
	Rank2 = "rbxassetid://130653910081354",
	Rank3 = "rbxassetid://133571915098240",
	Rank4 = "rbxassetid://127156498823090",
	Rank5 = "rbxassetid://109393849964799",
	Rank6 = "rbxassetid://99771145800838",
	Rank7 = "rbxassetid://74688011688756",
	Rank8 = "rbxassetid://118921556605617",
	Rank9 = "rbxassetid://92746771998258",
	Rank10 = "rbxassetid://106787367322406",
	UnlockPetSlot = "rbxassetid://134443140167323",
	UnlockLayer = "rbxassetid://133114359505516",
	IceBlock = "rbxassetid://114271909047905",
	CrystalPile = "rbxassetid://71686926692598",
	RobuxItems = "rbxassetid://92422350157527",
	WelcomeClock = "rbxassetid://107922631064655",
	Sunburst = "rbxassetid://104345534581209",
	Tick = "rbxassetid://90966859049520",
	ArrowRight = "rbxassetid://70392401434581",
	-- the breaking bonus (pets), the Ice Comet, the block bar's layer badges, Shatter Now, the crystal counter, empty lists
	-- (tools/icons: compose_icons.py --ui --render ...)
	Breaking = "rbxassetid://129983799225819",
	IceComet = "rbxassetid://103643763595843",
	Layer1 = "rbxassetid://117766488844101",
	Layer2 = "rbxassetid://115808091275037",
	Layer3 = "rbxassetid://130584089919657",
	Layer4 = "rbxassetid://72987008847106",
	Layer5 = "rbxassetid://104911213670161",
	Layer6 = "rbxassetid://81431209801071",
	ShatterBurst = "rbxassetid://110610016188818",
	Crystal = "rbxassetid://77485753443409",
	EmptyBox = "rbxassetid://76978877608183",
	-- each creature in colour (the UI tints it dark for a silhouette: the block bar, Shatter Now)
	Creature_SnowBunny = "rbxassetid://102930186485736",
	Creature_PenguinChick = "rbxassetid://90638889892604",
	Creature_FrostMouse = "rbxassetid://73484433232747",
	Creature_PuffinPal = "rbxassetid://127207300272430",
	Creature_ArcticFoxKit = "rbxassetid://107061271357059",
	Creature_SealPup = "rbxassetid://74768928835649",
	Creature_SnowyOwlet = "rbxassetid://102420112106000",
	Creature_IceHedgehog = "rbxassetid://93587786886736",
	Creature_PolarBearCub = "rbxassetid://119930659237069",
	Creature_GlacierOtter = "rbxassetid://80243750904065",
	Creature_NarwhalCalf = "rbxassetid://82749618085157",
	Creature_FrostTurtle = "rbxassetid://79860136169452",
	Creature_SnowLeopardCub = "rbxassetid://86545607158128",
	Creature_MiniYeti = "rbxassetid://126242471274640",
	Creature_CrystalStag = "rbxassetid://126126755194258",
	Creature_MammothCalf = "rbxassetid://102226424675487",
	Creature_IceWolfPup = "rbxassetid://106162880755192",
	Creature_FrostGriffin = "rbxassetid://80810444317747",
	Creature_FrostDragonHatchling = "rbxassetid://103526085013586",
	Creature_SnowPhoenix = "rbxassetid://122997637342935",
	Creature_AuroraFox = "rbxassetid://121340729606408",
	Creature_SpiritWhale = "rbxassetid://101741029818041",
	-- the Christmas event's holiday creatures
	Creature_GingerbreadPenguin = "rbxassetid://123272342576730",
	Creature_JingleReindeer = "rbxassetid://140109717034813",
}

-- Picture sheets (ShowcaseKit.SheetPicture): images of Cell x Cell cells, PerRow to a row, in the
-- order listed. Groups = { [group] = { { Image = id, Cells = { item ids } }, ... } }. Empty for now.
UITheme.Sheets = {
	Cell = 256,
	PerRow = 4,
	Groups = {},
}

-- The Robux shop's pictures, keyed by product or pass key: each item's own icon (store-assets/icons/<Key>.png, the same
-- picture its pass or product shows on Roblox), uploaded as group 921449746 (store-assets/icons/upload_manifest.json).
UITheme.ShopIcons = {
	DoubleCrystals = "rbxassetid://131705776991501",
	AutoPick = "rbxassetid://128157320198351",
	VIP = "rbxassetid://129017986101163",
	ExtraPetSlot = "rbxassetid://93352202718913",
	PetSquad = "rbxassetid://115580241616600",
	LuckyIce = "rbxassetid://88816695781186",
	CrystalPouch = "rbxassetid://120763290725450",
	CrystalSack = "rbxassetid://115150153958563",
	CrystalChest = "rbxassetid://127395572764298",
	GiantCrystalChest = "rbxassetid://138790188579452",
	ShatterNow = "rbxassetid://86229998669122",
	ServerFrostRush = "rbxassetid://87495287679712",
	MythicBlock = "rbxassetid://100064408369280",
	MythicBlock3 = "rbxassetid://124673337945227",
	DoubleWelcomeBack = "rbxassetid://71508070739548",
	LuckPotion = "rbxassetid://132581726799867",
	ServerLuck = "rbxassetid://76757575187793",
}
-- A rank's free Mythic Block (the Rebirth screen) shows the product's own picture.
UITheme.Icons.UnlockMythicBlock = UITheme.ShopIcons.MythicBlock
UITheme.Icons.MythicBlock = UITheme.ShopIcons.MythicBlock -- (the daily calendar's tiles)
UITheme.Icons.MythicBlock3 = UITheme.ShopIcons.MythicBlock3
-- Luck (the HUD readout, the Luck panel's sources, LuckConfig.Sources' Icon keys): the clover, the items' own pictures,
-- the rank badge (Rank: the player's own, chosen by the panel) and the Book.
UITheme.Icons.Luck = "rbxassetid://135303901705752"
UITheme.Icons.LuckyIce = UITheme.ShopIcons.LuckyIce
UITheme.Icons.LuckPotion = UITheme.ShopIcons.LuckPotion
UITheme.Icons.ServerLuck = UITheme.ShopIcons.ServerLuck

-- The showcase look (ShowcaseKit): window title, corner picture and close button sizes, in menu units.
UITheme.Showcase = { TitleSize = 92, TitleRise = 50, TitleOutline = 8, CornerIcon = 170, CloseSize = 78, SectionSize = 44, CardTitle = 38 }

-- The Codes window (CodesWindow.client), from its design (store-assets/visual-review/codes-redesign/figma/SPEC.md).
-- Sizes are pixels at 1920x1080: the window lays out in them under one UIScale (1 at 1080p), so it shrinks by
-- the same factor on every screen (Scale: the factor's rule). States: Empty, Success, NotFound, Expired,
-- AlreadyUsed (and Refused: the server's other refusals, in the red style).
UITheme.CodesWindow = {
	Colours = {
		Outline = rgb(11, 21, 38),
		Lip = rgb(6, 12, 23), -- the panel's and the tiles' hard shadow
		Subtitle = rgb(220, 235, 255),
		Input = rgb(14, 28, 51),
		Placeholder = rgb(127, 156, 196),
		Typed = WHITE,
		Footnote = rgb(159, 182, 214),
		Redeem = { rgb(75, 224, 138), rgb(31, 164, 87), rgb(14, 90, 46) }, -- top, bottom, lip
		Close = { rgb(255, 90, 100), rgb(212, 42, 58), rgb(122, 19, 32) },
		SuccessCard = { Fill = rgb(18, 58, 42), Outline = rgb(61, 209, 122) },
		Redeemed = rgb(140, 255, 178),
		Tile = { Top = rgb(46, 90, 143), Bottom = rgb(27, 53, 92), Outline = rgb(255, 211, 77) },
		Amount = rgb(255, 226, 122),
		-- the input's outline by state, and the error pills (fill, outline and "!" dot, text)
		Field = { Empty = rgb(62, 107, 163), Success = rgb(61, 209, 122), Red = rgb(255, 90, 106), Amber = rgb(255, 181, 71) },
		Pills = {
			Red = { Fill = rgb(74, 16, 25), Outline = rgb(255, 90, 106), Text = rgb(255, 212, 216) },
			Amber = { Fill = rgb(74, 50, 10), Outline = rgb(255, 181, 71), Text = rgb(255, 235, 194) },
		},
	},
	-- which look each result takes
	Styles = { Success = "Success", NotFound = "Red", Expired = "Red", Refused = "Amber", AlreadyUsed = "Amber" },
	RefusedText = "Try again in a moment", -- (any refusal but the four known results: never a silent failure)
	-- Text sizes below are the design's (Figma) sizes. Roblox draws Fredoka One about 15% smaller at the same size
	-- (measured against codes_window_states.png: the title 42 px tall against 49, REDEEM 109 px wide against 128), so
	-- the window multiplies every text size by FontScale. Outlines are the design's pixels as they are (they measured
	-- the same: the title's 8, REDEEM's 5).
	FontScale = 1.17,
	Width = 760,
	TopSpace = 44, -- transparent space above the panel: the ticket and the close button hang over its edge
	Panel = { Corner = 26, Outline = 6, Lip = 10, PadY = 26, PadX = 40, Gap = 18 },
	Ticket = { Size = 150, Rotation = -12, Centre = Vector2.new(52, 49) }, -- (a centre measured on the design's pictures)
	Close = { Size = 84, Corner = 20, Outline = 5, Lip = 6, X = 50, XOutline = 5, Centre = Vector2.new(740, 62) },
	Title = { Size = 64, Outline = 8, Height = 78 },
	Subtitle = { Size = 26, Height = 32 },
	Row = { Height = 76, Gap = 14 },
	Input = { Corner = 18, Outline = 3, StateOutline = 4, Pad = 24, Placeholder = 28, Typed = 30 },
	Redeem = { Width = 210, Corner = 20, Outline = 5, Lip = 6, Text = 32, TextOutline = 5 },
	Card = { Corner = 20, Outline = 3, PadY = 16, PadX = 20, Gap = 24, TickSize = 64, TickGap = 6, Redeemed = 34, RedeemedOutline = 5 },
	Tile = { Size = 132, Corner = 18, Outline = 4, Lip = 5, Gap = 14, Icon = 76, IconTop = 12, Amount = 26, AmountOutline = 4, AmountBottom = 8 },
	-- a code's only reward: one bigger tile beside the tick, so it feels like a reward
	BigTile = { Size = 170, Corner = 22, Outline = 4, Lip = 6, Icon = 100, IconTop = 12, Amount = 36, AmountOutline = 5, AmountBottom = 10 },
	Pill = { Outline = 3, PadY = 10, PadLeft = 14, PadRight = 26, Gap = 12, Dot = 40, DotOutline = 3, Bang = 28, Text = 26 },
	Footnote = { Size = 22, Height = 27, MinPx = 13.2 }, -- (MinPx: on a small phone it grows to stay this many screen px)
	-- the window's scale: the screen's height / Height (1 at 1080p, a TV a bit bigger; never under the menus' floor,
	-- UITheme.Scale.MenuFloor, so a phone starts from a readable size), made small enough that the
	-- tallest state (Success with one big tile: from the ticket's top, VisualTop px down the window (it hangs above the
	-- window), to the lip) fits the screen below Roblox's top bar with Margin px to spare, never under MinScale
	Scale = { Height = 1080, MinScale = 0.45, Margin = 4, VisualTop = -40 },
	Motion = { TileFrom = 0.6, TileTime = 0.12, TileStart = 0.18, ShakePx = 8, ShakeStep = 0.04 },
}
UITheme.Windows.Codes = {
	top = rgb(44, 79, 128), bottom = rgb(23, 42, 74), checker = rgb(0, 10, 30), title = WHITE, transparency = 0, outline = 6,
}

-- The redesigned windows' shell and buttons (store-assets/visual-review/ui-redesign/UI_STYLE.md, from the Codes window):
-- sizes in the window's units (menu units: UIKit.MenuScale), text sizes design sizes (x FontScale).
UITheme.Panel = {
	FontScale = 1.17,
	TopSpace = 44, -- clear room above the panel: the corner picture and the close button hang over its edge
	Corner = 26,
	Outline = 6,
	Lip = 10,
	PadTop = 14,
	PadX = 28,
	PadBottom = 22,
	Title = { Size = 64, Outline = 8, Height = 78, Gap = 8 },
	-- a short window (a phone: under Below units tall): the title sits on the panel's top edge, so the content keeps
	-- the height its row would take, the corner picture is smaller and the close button sits on the top edge too, both
	-- clear of the content's top (CloseY: the close button's centre from the panel's top, TopSpace included)
	Short = { Below = 560, TitleHeight = 70, TitleY = 2, ContentTop = 40, Picture = 100, PictureCentre = Vector2.new(38, 30), CloseY = 42 },
	Picture = { Size = 150, Rotation = -12, Centre = Vector2.new(52, 49) },
	Close = { Size = 84, Corner = 20, Outline = 5, Lip = 6, X = 50, XOutline = 5, Inset = Vector2.new(20, 62) },
	Colours = {
		Outline = rgb(11, 21, 38),
		Lip = rgb(6, 12, 23),
		Subtitle = rgb(220, 235, 255),
		Footnote = rgb(159, 182, 214),
		Input = rgb(14, 28, 51),
		InputOutline = rgb(62, 107, 163),
		Amount = rgb(255, 226, 122),
		Tile = { Top = rgb(46, 90, 143), Bottom = rgb(27, 53, 92), Outline = rgb(255, 211, 77) },
		Close = { rgb(255, 90, 100), rgb(212, 42, 58), rgb(122, 19, 32) },
	},
	-- a tile (a reward, an item): the square, its icon and amount
	Tile = { Corner = 18, Outline = 4, Lip = 5 },
	-- the pills (results, notices): fill, outline, text
	Pills = {
		Green = { Fill = rgb(18, 58, 42), Outline = rgb(61, 209, 122), Text = rgb(140, 255, 178) },
		Red = { Fill = rgb(74, 16, 25), Outline = rgb(255, 90, 106), Text = rgb(255, 212, 216) },
		Amber = { Fill = rgb(74, 50, 10), Outline = rgb(255, 181, 71), Text = rgb(255, 235, 194) },
		Blue = { Fill = rgb(14, 28, 51), Outline = rgb(62, 107, 163), Text = WHITE },
	},
}
UITheme.Windows.Panel = UITheme.Windows.Codes

-- The chunky buttons of the redesigned screens (UIKit.Chunky): by meaning, as UITheme.Buttons; top, bottom and the lip.
UITheme.Chunky = {
	Corner = 20,
	Outline = 5,
	Lip = 6,
	Kinds = {
		Go = { rgb(75, 224, 138), rgb(31, 164, 87), rgb(14, 90, 46) }, -- the primary green (the Codes window's REDEEM)
		Buy = { rgb(75, 224, 138), rgb(31, 164, 87), rgb(14, 90, 46) },
		Done = { rgb(84, 104, 138), rgb(48, 64, 94), rgb(22, 30, 46) }, -- unselected, equipped elsewhere, disabled
		Locked = { rgb(255, 90, 100), rgb(212, 42, 58), rgb(122, 19, 32) },
		Neutral = { rgb(80, 175, 255), rgb(28, 96, 215), rgb(12, 44, 110) }, -- the selected tab, neutral actions
		Gift = { rgb(185, 140, 255), rgb(118, 72, 230), rgb(56, 30, 120) },
		Gold = { rgb(255, 226, 100), rgb(240, 160, 30), rgb(122, 74, 8) },
		Close = { rgb(255, 90, 100), rgb(212, 42, 58), rgb(122, 19, 32) },
		Frost = { rgb(230, 244, 255), rgb(150, 190, 225), rgb(70, 96, 130) },
		Shatter = { rgb(255, 128, 64), rgb(222, 38, 32), rgb(110, 16, 12) },
	},
}

-- The Daily window's calendar (store-assets/visual-review/ui-redesign/daily/SPEC.md), in the window's units: the day
-- tiles (a hard lip in a dark shade of the tile's bottom colour), the day tabs (blue, today's gold: UITheme.Chunky's
-- Neutral and Gold), today's tile's gold outline.
UITheme.DailyWindow = {
	Tile = { Corner = 18, Outline = 5, Lip = 6, LipShade = 0.55 },
	Tab = { Corner = 14, Outline = 4, Lip = 4, Text = 30 },
	Outline = UITheme.Panel.Colours.Outline,
	Today = rgb(255, 211, 77),
}

-- The Settings window (store-assets/visual-review/ui-redesign/settings/SPEC.md), in the window's units: the volume rows
-- (an icon, then the slider: the input's fill, a green bar, a white knob) and the switch tiles (an icon, a short name,
-- an ON / OFF toggle: the chunky Go and Locked colours). Compact: a phone's short window.
UITheme.SettingsWindow = {
	Row = 72,
	RowCompact = 50,
	RowGap = 14,
	Slider = { Height = 34, Knob = 46, KnobOutline = 4, Track = 3 },
	Switch = { Icon = 84, IconCompact = 34, Name = 22, NameMin = 18, NameRoom = 50, Toggle = 30, ToggleHeight = 54, ToggleCompact = 44, Gap = 14 },
}

-- The Rebirth window (store-assets/visual-review/ui-redesign/rebirth/SPEC.md), in the window's units: the Resets and
-- Kept strips (a pill's colours, fully rounded: a word, then its pictures, Icon x the strip's height; Apart between the
-- two side by side) and the level bar (the input look). Compact: a phone's short window.
UITheme.RebirthWindow = {
	Strip = { Height = 58, HeightCompact = 44, Text = 26, Pad = 18, Gap = 10, IconGap = 6, Icon = 0.82, Apart = 16 },
	Bar = { Text = 24 }, -- (its look: ShowcaseKit.InputBar)
}

UITheme.Sizes = {
	Outline = 4, -- windows, cards, buttons
	ThinOutline = 3, -- tiles, troughs, fields
	WindowCorner = 16,
	CardCorner = 12,
	ButtonCorner = 8,
	Pad = 12, -- inside windows and cards
	Gap = 10, -- between cards and rows
	TitleRise = 44, -- how far a window's title rides above its top edge
	CloseSize = 58,
}

-- The HUD (HUD.client, ShowcaseKit's HUD pieces), from its redesign (store-assets/visual-review/ui-redesign/hud/SPEC.md,
-- in the style of ui-redesign/UI_STYLE.md). Sizes are px at 1920x1080 under one UIScale per element: the factor is the
-- viewport's height / Height (a TV: x TenFoot), never under Floor (a phone: a tile 58 px, its label 13+ px); round
-- buttons never under RoundMinPx on screen. Text sizes are design sizes: TextSize = size x FontScale.
UITheme.Hud = {
	FontScale = 1.17,
	Scale = { Height = 1080, Floor = 0.48 },
	Margin = 16,
	TouchMargin = 12,
	Outline = rgb(11, 21, 38),
	Lip = rgb(6, 12, 23),
	Thumbstick = 0.36, -- touch: the bottom share of the screen kept for the thumbstick (at most ThumbstickMax px)
	ThumbstickMax = 170,
	-- the menu's big square tiles (ShowcaseKit.HudButton)
	Tile = {
		Size = 120,
		Gap = 8,
		Corner = 18,
		Outline = 5,
		Lip = 6,
		LipShade = 0.45, -- the lip: the palette's bottom colour times this
		Checker = 26,
		CheckerFade = { 0.88, 0.94 },
		Icon = 112,
		IconCentre = 52 / 120, -- (the icon's centre, a share of the tile's height from its top)
		Label = 30,
		LabelOutline = 5,
		LabelBox = Vector2.new(128, 36),
		LabelBottom = 2,
		MinPx = 13,
	},
	-- the "!" over a tile's top-right corner: colours by meaning (top, bottom)
	Alert = {
		Size = 40,
		Corner = 9,
		Outline = 4,
		Inset = 6,
		Bang = 30,
		BangOutline = 3,
		Bob = 5,
		Tilt = 6,
		Speed = 3,
		Colours = {
			Red = { rgb(255, 90, 100), rgb(212, 42, 58) }, -- ready, go
			Amber = { rgb(255, 200, 90), rgb(240, 138, 30) }, -- a warning
			Gold = { rgb(255, 240, 110), rgb(255, 180, 30) }, -- a Golden combine ready
		},
	},
	Progress = { Size = 26, Outline = 4, Height = 34, Top = 2 }, -- "50%" just inside a tile's top edge
	-- REBIRTH's nudge (ready, nothing to buy): its outline pulses to gold and Grow px thicker, its icon Icon bigger,
	-- Speed radians a second (about one pulse every 2.6 s); its gain in gold on the top edge
	Nudge = { Glow = rgb(255, 211, 77), Grow = 3, Icon = 0.08, Speed = 2.4 },
	Counter = { Width = 460, Height = 104, Icon = 92, NumberX = 100, Number = 72, NumberOutline = 7, NumberHeight = 74,
		-- the number's own box: tall enough for its text (drawn about 84 tall), centred where a NumberHeight box would be, so
		-- Roblox's TextFits holds while it pulses
		NumberBox = 92,
		NumberFade = { WHITE, rgb(155, 232, 255) }, RateX = 104, Rate = 30, RateOutline = 4, RateColour = rgb(255, 211, 77),
		-- a small pulse as crystals come in (the icon most, the number a little), at most once every Every seconds
		Pulse = { Icon = 0.16, Number = 0.06, Seconds = 0.25, Every = 0.12 } },
	-- the friend boost line: the Friends icon, the big "+N%" over a small "Friend Boost", and the green "+" (invite)
	Friends = { Height = 92, Icon = 84, Gap = 8, Number = 52, NumberOutline = 6, NumberHeight = 58, Caption = 26,
		CaptionOutline = 4, Idle = rgb(235, 244, 255), Active = rgb(255, 170, 225), CaptionColour = rgb(200, 225, 255),
		Plus = 72, PlusText = 60, PlusGap = 12 },
	-- the red pill just under the block bar while there are too many pets (centred; never over the counter, menu or offer)
	Warning = { Height = 58, Icon = 52, Text = 28, Outline = 5, Gap = 8, Fill = { rgb(255, 92, 104), rgb(200, 36, 54) } },
	Grid = { Top = 136, TouchTop = 8, AlertRoom = 14 },
	Plot = { Size = 136, Bottom = 14 },
	-- round dark corner buttons (settings, the luck readout)
	Round = { Size = 76, Icon = 52, Outline = 5, Lip = 5, Fill = { rgb(36, 57, 92), rgb(14, 28, 51) }, Gap = 12, MinPx = 44,
		LuckIcon = 56, LuckText = 26, LuckOutline = 4, LuckColour = rgb(140, 255, 154) },
	Chip = { Height = 52, Icon = 46, Text = 26, Outline = 4, Fill = rgb(14, 28, 51), FillTransparency = 0.1, Gap = 10 },
	-- the Rhythm Streak's meter (StreakMeter): a dark pill hanging under the block bar (Hang), its 8 note pips rising like
	-- the scale (Low to High), lit in turn as the streak climbs (Lit; Top at the top step, with the gold outline), and the
	-- multiplier in gold; Pop: a new step's pip, Pulse: the pill on a step (TopPulse reaching the top); a break shatters
	-- it into Shards of frost over ShatterSeconds, the final blow's chord flashes it over ResolveSeconds; a cycle's
	-- Crescendo lights every pip gold and bursts them into sparkles
	Streak = { Height = 56, Outline = 5, Lip = 5, PadLeft = 20, PadRight = 18, Gap = 14, Hang = 6,
		Fill = { rgb(36, 57, 92), rgb(14, 28, 51) }, TopOutline = rgb(255, 211, 77),
		Pip = { Width = 14, Gap = 6, Low = 14, High = 38, Corner = 4, Outline = 2 },
		Off = rgb(48, 74, 112), Lit = { rgb(240, 253, 255), rgb(110, 214, 255) }, Top = { rgb(255, 244, 150), rgb(255, 176, 36) },
		Text = 32, TextOutline = 5, TextColour = rgb(255, 214, 64), TextBox = Vector2.new(96, 46),
		Pop = 1.6, Pulse = 1.12, TopPulse = 1.25, PulseSeconds = 0.28,
		Shards = 7, ShardSize = 12, ShardColour = rgb(225, 248, 255), ShatterSeconds = 0.5, ResolveSeconds = 0.5,
		-- the Crescendo: every pip lit gold at once, Sparkles bursting out of them over CrescendoSeconds (BigSparkles for
		-- the big one), the pill pulsing CrescendoPulse (BigPulse), the multiplier showing the Crescendo's "x3"
		CrescendoSeconds = 0.6, Sparkles = 14, BigSparkles = 24, SparkleSize = 10,
		SparkleColours = { rgb(255, 230, 120), rgb(255, 255, 255), rgb(255, 190, 60) }, CrescendoPulse = 1.3, BigPulse = 1.45 },
	-- offer buttons (Shatter Now): the price hangs under the bottom edge
	Offer = {
		Size = Vector2.new(340, 100),
		Corner = 22,
		Outline = 6,
		Lip = 8,
		LipColour = rgb(122, 19, 32),
		Fill = { rgb(255, 138, 61), rgb(224, 38, 42) },
		Rim = rgb(255, 214, 70),
		Text = 40,
		TextOutline = 6,
		Picture = 150,
		Price = 30,
		PriceOutline = 5,
		PriceColour = rgb(124, 255, 107),
		RobuxIcon = 30,
		Right = 24,
		Centre = 0.6,
		BigScale = 1.25,
	},
}

-- Responsive scale: min(screen / Baseline) clamped to [Min, Max], times Menu, never below MenuFloor
-- (menus stay big and tappable on phones). The HUD uses Hud x the menu scale.
-- TenFoot: a TV across the room (a console) draws the menus and the HUD this much bigger; a gamepad on a PC monitor
-- doesn't (UIKit.IsTenFoot).
-- The gamepad selection rim (UIKit.SelectionRim): the ring picture tinted gold, Outset px outside the control.
UITheme.SelectionRim = {
	Image = UITheme.Icons.SelectionRing or "",
	Colour = rgb(255, 214, 70),
	SliceCenter = Rect.new(16, 16, 48, 48),
	SliceScale = 1,
	Outset = 6,
}

UITheme.Scale = { Baseline = Vector2.new(1050, 620), Min = 0.52, Max = 1.18, Menu = 0.95, MenuFloor = 0.75, Hud = 0.75, TenFoot = 1.2 }

UITheme.Motion = { Hover = 1.05, Press = 0.94, HoverTime = 0.08, PressTime = 0.05, ReleaseTime = 0.12, OpenTime = 0.22, CloseTime = 0.12 }

UITheme.Blur = { Menu = 8 } -- while a window is open

-- The block bar at the top centre of the HUD (HUD.client, BlockBar), in px at 1920x1080 (UITheme.Hud's scale): the
-- bar's Width and the track's Height (Outline px round it, a hard Lip px under it), the level Badge (a rounded square on
-- its left end, coloured by the layer: LayerColours; the level number on its bottom edge), the creature Icon (a
-- rounded square on its right end), the HP and level text (design sizes, x UITheme.Hud.FontScale), the normal Fill and, during Comet Power, the Gold look: the bar grows to PowerScale, a shine sweeps across it
-- every ShineSeconds, it shakes HitShake px on a hit and StageShake px at a crack stage (ReducedShake times that with
-- reduced effects), sparks fly off its edges (SparksPerSecond, none with reduced effects).
UITheme.BlockBar = {
	TapWord = rgb(255, 244, 170), -- the final blow's "TAP!" over the HP (the block waits for your own hit)
	Width = 760,
	Height = 64,
	Outline = 6,
	Lip = 8,
	Badge = 108,
	BadgeCorner = 24,
	BadgeIcon = 84,
	Icon = 92,
	IconCorner = 22,
	HpText = 36,
	HpOutline = 5,
	LevelText = 36,
	LevelOutline = 5,
	Fill = { rgb(150, 235, 255), rgb(40, 140, 230) },
	Track = rgb(14, 28, 50),
	LayerColours = { rgb(205, 225, 245), rgb(110, 190, 255), rgb(50, 95, 200), rgb(90, 230, 240), rgb(30, 120, 120), rgb(60, 40, 50) },
	Gold = { Fill = { rgb(255, 236, 120), rgb(255, 150, 30) }, Outline = rgb(255, 205, 60), Glow = rgb(255, 240, 170) },
	PowerScale = 1.15,
	ShineSeconds = 1.6,
	HitShake = 2.5,
	StageShake = 8,
	ReducedShake = 0.3,
	SparksPerSecond = 9,
	-- the fill as a slab of ice: a pale frosty band along its top (BandTransparency), light diagonal Streaks fixed
	-- along the bar ({ where 0-1, width px, transparency }), the crack lines (Crack; GoldCrack during Comet Power) and
	-- the chipped-off flakes
	Ice = {
		BandTransparency = 0.55,
		Streaks = { { 0.12, 5, 0.6 }, { 0.17, 2, 0.7 }, { 0.41, 7, 0.72 }, { 0.63, 3, 0.62 }, { 0.68, 2, 0.75 }, { 0.88, 6, 0.7 } },
		Crack = rgb(16, 58, 112),
		GoldCrack = rgb(150, 70, 10),
		CrackTransparency = 0.1,
		CrackShimmer = 0.35, -- the white edge beside each crack line
		Flake = rgb(225, 246, 255),
	},
}
-- The "Added to the Book" card (BookMoment.client): Size px (menu units), at most ScreenShare of the screen's height;
-- it pops in (PopSeconds), the NEW! sticker stamps (StampSeconds), it holds (HoldSeconds; a tap skips), flies into the
-- BOOK button (FlySeconds, shrinking to EndScale) and the % counts up (CountSeconds). Sparkles per stamp (none with
-- reduced effects). A completed page's flourish shows FlourishSeconds. Below banners (30), above windows (20).
UITheme.BookMoment = {
	DisplayOrder = 29,
	Size = Vector2.new(250, 330),
	ScreenShare = 0.62,
	AfterRescueSeconds = 0.35,
	PopSeconds = 0.32,
	StampSeconds = 0.16,
	HoldSeconds = 1.1,
	FlySeconds = 0.6,
	EndScale = 0.12,
	CountSeconds = 0.45,
	Sparkles = 10,
	FlourishSeconds = 2.2,
}
-- The tutorial's spotlight (Spotlight): the screen goes black at Darkness (0..1 opacity) round a cut-out with rounded
-- Corner (px), Padding px round the target, and a Glow ring pulsing PulseSpeed (radians/s); the instruction is
-- TextSize, at most TextWidth px wide. Above windows (20), below banners and notices (30+) and the debug windows.
UITheme.Spotlight = {
	DisplayOrder = 25,
	Darkness = 0.6,
	Corner = 14,
	Padding = 8,
	Glow = rgb(190, 240, 255),
	GlowWidths = { 4, 9 }, -- the bright ring round the cut-out and the soft one outside it
	PulseSpeed = 4,
	-- The instruction: a small panel card (ShowcaseKit.PanelBox) with the step's picture and the words, in the new
	-- HUD's px (UIKit.HudPx: 30 px words on a 1080p PC, 14.4 on a phone).
	Bubble = { TextSize = 30, TextOutline = 4, TextWidth = 440, Picture = 64, PadX = 22, PadY = 14, Gap = 14 },
	-- The pointer: the ice arrow (Icons.ArrowRight) between the bubble and the cut-out, turned to point at the cut-out
	-- and bobbing toward it (Bob units every BobSeconds).
	Arrow = { Size = 72, Bob = 10, BobSeconds = 0.9, Gap = 6 },
	FadeSeconds = 0.2,
}
UITheme.WindowTransparency = 0.08

return UITheme
