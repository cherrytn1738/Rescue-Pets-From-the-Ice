-- Game-wide settings shared by the server and clients (docs/GAME_DESIGN.md, "Technical design").
return {
	Version = 1,
	-- The save's content version (PlayerData): BUMP IT whenever a creature, building, upgrade, tool, variant or title
	-- id is added, in the same commit (tests/ContentVersion.spec.luau fails until you do). Every save records it, and a
	-- server whose number is lower (one still running the old version after an update) refuses to load that record
	-- instead of dropping the ids it doesn't know and writing the rest back (the player's new pets would be lost).
	SaveContentVersion = 1,
	GameName = "Rescue Pets From the Ice",

	-- Tapping: the client counts taps and sends the total every BatchSeconds; the server allows up to
	-- MaxPerSecond (a short burst of up to BurstSeconds' worth is allowed, then the rate) and quietly ignores
	-- the rest (Auto Pick's taps count inside the same cap). Faster clicking helps up to the cap, not past it.
	Taps = {
		BatchSeconds = 0.25,
		-- TapBatch events themselves, whatever their taps: the client sends 4 a second and one more at a finisher's
		-- contact, so more than BatchesPerSecond (a burst of BatchBurst) is a flood, dropped unanswered (each answer
		-- sets attributes every client receives)
		BatchesPerSecond = 8,
		BatchBurst = 16,
		MaxPerSecond = 10,
		BurstSeconds = 1,
		RateWindowSeconds = 5, -- the HUD's crystals/s counts taps over this window
		-- A batch's taps count only from within MaxDistance studs (horizontal) of the block's footprint: the longest
		-- strike distance (SwingConfig.Reach, about 6.7) and room for lag and a dash's end. The server samples where
		-- each player stands every SampleSeconds; a batch counts if the player was in range within RangeGrace seconds
		-- (they may have walked off since the contact), and one from a player not seen in range yet waits up to
		-- RangeWait seconds for their position to arrive (the end of a dash), then is dropped quietly.
		MaxDistance = 9,
		SampleSeconds = 0.1,
		RangeGrace = 1,
		RangeWait = 0.3,
		-- Auto Pick (SWING_SPEC section 11): each tap is shown first (GameEvent "AutoSwing" to the owner, who swings) and
		-- lands AutoPickLead seconds later, about a swing's contact time, so the HP drops with the contact
		AutoPickLead = 0.12,
	},

	-- The PLOT button (the HUD; GoHome): the server moves you to your plot's tapping spot, facing your ice block, at most
	-- once every CooldownSeconds. It first streams your plot in around the spot (waiting at most StreamSeconds), so you
	-- never land in an empty area. Everyone within PoofRange studs sees the snow poof where you leave and arrive.
	Teleport = { CooldownSeconds = 3, StreamSeconds = 3, PoofRange = 150 },

	-- The server tick: building damage, block HP and crystals, this many times a second.
	TicksPerSecond = 4,

	-- The Ice Comet (docs/GAME_DESIGN.md, "Social and events"): every MinSeconds-MaxSeconds an Ice Comet lands in the
	-- plaza and stays StaySeconds, then cracks apart and fades (FadeSeconds, on the clients). Any player who walks
	-- within Radius studs of it and taps it once gets Comet Power: x PowerMultiplier breaking (damage) for PowerSeconds,
	-- at most once per player per comet. The server allows RangeSlack more studs than the client asks from (a moving
	-- player's position lags a little). GO! on the landing announcement puts a player ArriveDistance studs from the
	-- comet's centre (the PLOT button's rules and cooldown): inside Radius, so their first tap there reaches it, and
	-- clear of its collider (a 7.5-stud ball) and its mesh (about 9.5 studs across). Once that tap gives Comet Power,
	-- ReturnSeconds later, they go back to their block within tap range (the spot they left, if they were in range
	-- there, else their plot's tap spot); so does anyone on a GO! trip still within ReturnNear studs when the comet goes.
	IceComet = {
		MinSeconds = 300,
		MaxSeconds = 480,
		StaySeconds = 60,
		FadeSeconds = 3,
		PowerSeconds = 60,
		PowerMultiplier = 2,
		Radius = 12,
		RangeSlack = 4,
		ArriveDistance = 8,
		ReturnSeconds = 1.5,
		ReturnNear = 30,
	},

	-- The daily crystal chest: once a UTC day, IncomeSeconds of the player's crystals per second (at
	-- least Minimum). Our starting values; the doc names the chest, not the amount.

	-- The group reward: members of the game's group earn +10% crystals.
	Group = { Id = 921449746, Bonus = 0.10 },

	-- The tutorial (TutorialService, TutorialGuide.client; docs/GAME_DESIGN.md "UI and controls"): 1 tap the ice, 2 build
	-- an Ice Pick Post, 3 free a creature, 4 equip the pet, 5 buy a better tool (Tool: the Stone Hammer, in UPGRADES),
	-- 6 done (Done). While it isn't done, the HUD keeps its menu alerts (BUILD, UPGRADES, DAILY, ADVENT) hidden, and the
	-- Shatter Now offer waits ShatterOfferAfter seconds more once it ends in the session (its first blocks are quick).
	Tutorial = { Done = 6, ToolStep = 5, Tool = "Tool2", ShatterOfferAfter = 180 },

	-- The plaza leaderboards (OrderedDataStore). Crystals are stored as floor(log10(total) * 1000)
	-- (OrderedDataStore holds whole numbers up to about 9e18); rebirths and rescues as they are. Studio
	-- uses its own boards. Written and read every RefreshSeconds.
	Leaderboards = {
		RefreshSeconds = 120,
		Top = 10,
		Boards = {
			{ Id = "Crystals", Title = "All-time crystals", Field = "CrystalsAllTime", Log = true },
			{ Id = "Rebirths", Title = "Rebirths", Field = "Rebirths" },
			{ Id = "Rescued", Title = "Creatures rescued", Field = "CreaturesRescued" },
		},
	},
}
