-- Settings spec: the real SettingsService (the SaveSettings remote) against fakes: what it saves, and what an exploiter's
-- junk does (nothing). Nothing real is touched.
-- Run: python tools/run_specs.py Settings
return function(sources)
	local passed = 0
	local function check(condition, message)
		assert(condition, "FAILED: " .. message)
		passed += 1
	end

	local clock = 100
	local data = nil
	local published, autoEquipped = 0, 0
	local attributes = {}
	local player = { Name = "Tester", UserId = 5, SetAttribute = function(_, key, value) attributes[key] = value end }
	local server = {
		PlayerData = {
			Edit = function() return data end,
			Publish = function() published += 1 end,
			OnLoaded = function() end,
		},
		PetService = { AutoEquip = function() autoEquipped += 1 end },
	}
	local chunk = assert(loadstring(sources.SettingsService, "SettingsService"))
	setfenv(chunk, setmetatable({
		game = { GetService = function(_, name)
			if name == "Players" then
				return { PlayerRemoving = { Connect = function() end } }
			end
			return {}
		end },
		script = { Parent = server },
		require = function(module) return module end,
		os = { clock = function() return clock end },
	}, { __index = getfenv() }))
	local SettingsService = chunk()
	local function save(settings)
		clock += 1 -- (past the half-second limit)
		return SettingsService.Save(player, settings)
	end
	local function fresh()
		data = { Settings = { Music = 0.5, Sounds = 0.8, ReducedEffects = false, AutoEquip = true, DayNight = true, SantaHats = true } }
	end

	fresh()
	check(save({ Music = 0.3, Sounds = 0.6, ReducedEffects = true, SantaHats = false }), "a normal save goes through")
	check(data.Settings.Music == 0.3 and data.Settings.Sounds == 0.6 and data.Settings.ReducedEffects == true and data.Settings.SantaHats == false,
		"...and is saved")
	check(data.Settings.AutoEquip == true and data.Settings.DayNight == true, "...the switches left out keep their saved values")
	check(attributes.MusicVolume == 0.3 and attributes.SfxVolume == 0.6 and attributes.ReducedEffects == true, "...and the player's attributes follow")
	check(save({ Music = 0.3, Sounds = 0.6, ReducedEffects = true }) and data.Settings.SantaHats == false, "Santa hats left out: still off")
	check(save({ Music = 0.3, Sounds = 0.6, ReducedEffects = true, SantaHats = true }) and data.Settings.SantaHats == true, "...and back on")

	-- an exploiter's junk: refused, and the save keeps what it had
	local function unchanged(settings, why)
		local before = game:GetService("HttpService"):JSONEncode(data.Settings)
		local beforePublished = published
		local ok = save(settings)
		check(not ok and game:GetService("HttpService"):JSONEncode(data.Settings) == before and published == beforePublished, why)
	end
	unchanged("Music", "a string instead of the settings")
	unchanged(nil, "nothing at all")
	unchanged({ Music = 0 / 0, Sounds = 0.5, ReducedEffects = false }, "a NaN volume")
	unchanged({ Music = "1", Sounds = 0.5, ReducedEffects = false }, "a volume that isn't a number")
	unchanged({ Music = 0.5, Sounds = 0.5 }, "reduced effects left out")
	unchanged({ Music = 0.5, Sounds = 0.5, ReducedEffects = "yes" }, "reduced effects that isn't true or false")
	unchanged({ Music = 0.5, Sounds = 0.5, ReducedEffects = false, SantaHats = "off" }, "Santa hats that isn't true or false")
	unchanged({ Music = 0.5, Sounds = 0.5, ReducedEffects = false, SantaHats = 0 }, "...nor a number")
	unchanged({ Music = 0.5, Sounds = 0.5, ReducedEffects = false, DayNight = {} }, "a day-night switch that isn't true or false")
	unchanged({ Music = 0.5, Sounds = 0.5, ReducedEffects = false, AutoEquip = 1 }, "an auto-equip switch that isn't true or false")

	-- huge or negative volumes are clamped; unknown keys are never saved
	check(save({ Music = math.huge, Sounds = -1e9, ReducedEffects = false, Admin = true, Crystals = 1e12 }), "out-of-range volumes still save...")
	check(data.Settings.Music == 1 and data.Settings.Sounds == 0, "...clamped to 0-1")
	check(data.Settings.Admin == nil and data.Settings.Crystals == nil and data.Crystals == nil, "keys the settings don't have are never saved")
	local keys = 0
	for _ in data.Settings do
		keys += 1
	end
	check(keys == 6, "the saved settings are exactly the six known ones")

	-- spam: at most one save every half second
	clock += 1
	check(SettingsService.Save(player, { Music = 0.2, Sounds = 0.2, ReducedEffects = false }), "a save...")
	clock += 0.1
	check(not SettingsService.Save(player, { Music = 0.9, Sounds = 0.9, ReducedEffects = false }) and data.Settings.Music == 0.2,
		"...and another 0.1 s later is refused")

	-- auto-equip turned on equips the best pets at once; data not loaded yet: refused
	data.Settings.AutoEquip = false
	check(save({ Music = 0.2, Sounds = 0.2, ReducedEffects = false, AutoEquip = true }) and autoEquipped == 1, "turning auto-equip on equips at once")
	data = nil
	check(not save({ Music = 0.2, Sounds = 0.2, ReducedEffects = false }), "before the save has loaded: refused")

	return passed
end
