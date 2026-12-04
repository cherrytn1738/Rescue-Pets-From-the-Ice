--[[
EventConfig: the game's seasonal events (docs/GAME_DESIGN.md, "Christmas event"). One switch per event, with no
dates: an event is DefaultOn until the developer switches it Off in the admin window (saved for every server, and it
stays off through restarts and new servers until switched On again); EventService publishes it as the Workspace
attribute <Id>On (ChristmasOn) for every client. The debug menu (Studio) switches it for one test server. Everything
an event adds appears only while it is on and goes away cleanly when it is switched off; what a player earned (pets,
saved progress, skins) is kept.

 * Christmas.DefaultOn      on while nothing is saved (the admin window's switch saves On or Off).
 * Christmas.PresentBlock   Chance of a new block arriving as a Present Block (never a Mythic Block bought with
                            Robux, never the first run's guaranteed Rare), and the holiday creature inside: one of
                            Creatures whose FirstLayer the block's layer has reached, by Weight. FirstAfterRescues:
                            a player's first Present Block comes once they've freed this many creatures.
 * Christmas.Advent         the advent calendar, on real December dates (UTC): no door before 1 December, then one
                            door a day from 1 to Days December; a missed door still opens until the event is switched
                            off; NewSeasonMonth: from this month on the calendar is this year's (a new, empty one),
                            before it last December's; Doors[day] is the reward (a PurchaseRewards reward:
                            CrystalBundle = Seconds of the player's income, at least Minimum crystals; CometPower =
                            Seconds of Comet Power; Pet = a pet, Golden or not).
 (The event's music is AudioConfig.EventMusic.Christmas: it replaces AudioConfig.Music while the event is on.)
 * Christmas.Lights         how bright the string lights and the tree's lights are in each day-night look.
 * Christmas.PlayerHat      the Santa hat every avatar wears (PlayerHats): the rim's width over the head's width,
                            how far it sinks onto the head and leans back and to the side, and how it sits on big
                            hair (lifted by a share of the hair's height over the head, at most MaxLift head widths,
                            and widened to the hair, at most MaxWiden times; any hair at all lifts it at least AnyHairLift and widens it
                            AnyHairWiden: an R6 hair is drawn by a mesh scale its box doesn't show).
Checked against the design doc by tests/Event.spec.luau.
]]
local EventConfig = {}

EventConfig.Christmas = {
	Id = "Christmas",
	DefaultOn = true,

	PresentBlock = {
		Chance = 1 / 8,
		-- a player who has never found a holiday creature gets a Present Block as soon as they have freed this many
		-- creatures (1: the block right after the tutorial's), so every new player meets one in their first minutes
		FirstAfterRescues = 1,
		Creatures = {
			{ Id = "GingerbreadPenguin", Weight = 75 },
			{ Id = "JingleReindeer", Weight = 25 },
		},
	},

	Advent = {
		Month = 12,
		Days = 25,
		NewSeasonMonth = 7, -- January to June still belong to last December's calendar
		Minimum = 100, -- crystals: a crystal door is worth at least this (a brand-new player's income is tiny)
		Doors = {
			{ Kind = "CrystalBundle", Seconds = 5 * 60 }, -- 1
			{ Kind = "CrystalBundle", Seconds = 5 * 60 },
			{ Kind = "CrystalBundle", Seconds = 6 * 60 },
			{ Kind = "CrystalBundle", Seconds = 6 * 60 },
			{ Kind = "CrystalBundle", Seconds = 7 * 60 }, -- 5
			{ Kind = "CometPower", Seconds = 10 * 60 },
			{ Kind = "CrystalBundle", Seconds = 8 * 60 },
			{ Kind = "CrystalBundle", Seconds = 8 * 60 },
			{ Kind = "LuckPotion", Seconds = 15 * 60 }, -- 9: a 15-minute Luck Potion (LuckService)
			{ Kind = "CrystalBundle", Seconds = 10 * 60 }, -- 10
			{ Kind = "CrystalBundle", Seconds = 10 * 60 },
			{ Kind = "CometPower", Seconds = 10 * 60 },
			{ Kind = "CrystalBundle", Seconds = 12 * 60 },
			{ Kind = "CrystalBundle", Seconds = 12 * 60 },
			{ Kind = "LuckPotion", Seconds = 15 * 60 }, -- 15
			{ Kind = "CrystalBundle", Seconds = 14 * 60 },
			{ Kind = "CrystalBundle", Seconds = 15 * 60 },
			{ Kind = "CometPower", Seconds = 10 * 60 },
			{ Kind = "CrystalBundle", Seconds = 16 * 60 },
			{ Kind = "CrystalBundle", Seconds = 18 * 60 }, -- 20
			{ Kind = "LuckPotion", Seconds = 15 * 60 }, -- 21
			{ Kind = "CrystalBundle", Seconds = 22 * 60 },
			{ Kind = "CrystalBundle", Seconds = 25 * 60 },
			{ Kind = "CrystalBundle", Seconds = 30 * 60 },
			{ Kind = "Pet", CreatureId = "GingerbreadPenguin", Golden = true }, -- 25
		},
	},

	-- The Santa hat on every player's avatar (PlayerHats), in head widths and degrees.
	PlayerHat = { RimWidth = 1.08, Sink = 0.16, Lean = 6, Tilt = 4, HairLift = 0.55, MaxLift = 0.8, MaxWiden = 1.25,
		AnyHairLift = 0.15, AnyHairWiden = 1.08 },

	-- String lights and the tree's lights: how much of their colour shows in each LightingConfig look (dimmer by day,
	-- full at dusk and night). Star: the tree star's PointLight (one of the event's only two real lights, for phones).
	Lights = {
		Day = 0.45, PinkDusk = 1, Night = 1,
		Star = { Brightness = 2.2, Range = 34, DayBrightness = 0.6, Color = Color3.fromRGB(255, 214, 120) },
		Base = { Brightness = 1.2, Range = 24, DayBrightness = 0, Color = Color3.fromRGB(255, 196, 140) },
	},

	-- Where the decorations stand (DecorService; studs, the plaza's centre at the origin; degrees as the plaza's: 0 =
	-- +Z, the path to plot 1, every path 45 degrees on). The tree stands in the middle; while it does, the spawn moves to
	-- SpawnAt (in front of it, facing the tree). Collider: the tree's invisible cylinder (radius, height).
	Decor = {
		SpawnAt = Vector3.new(0, 0.5, 24),
		TreeCollider = { Radius = 12, Height = 14 },
		CaneRadius = 66, -- a candy cane on each side of every path's entrance
		CaneDegrees = 8, -- (from the path's middle line: the path is 12 studs wide)
		Props = {
			{ Model = "DecoratedPine", Radius = 62, Degrees = 22.5 },
			{ Model = "PresentStackA", Radius = 55, Degrees = 17, Turn = 30 },
			{ Model = "PresentStackB", Radius = 56, Degrees = 29, Turn = -20 },
			{ Model = "DecoratedPine", Radius = 63, Degrees = 67.5 }, -- behind the daily chest
			{ Model = "PresentStackC", Radius = 50, Degrees = 59, Turn = 15 }, -- beside it
			{ Model = "DecoratedPine", Radius = 63, Degrees = 112.5 }, -- behind the group chest
			{ Model = "PresentStackA", Radius = 50, Degrees = 121, Turn = -35 },
			{ Model = "PresentStackB", Radius = 61, Degrees = 302, Turn = 10 }, -- beside the codes kiosk
			{ Model = "PresentStackC", Radius = 60, Degrees = 330, Turn = 40 }, -- by the snow garden
		},
	},
}

EventConfig.Events = { EventConfig.Christmas }

function EventConfig.Get(id: string)
	for _, event in EventConfig.Events do
		if event.Id == id then
			return event
		end
	end
	return nil
end

return EventConfig
