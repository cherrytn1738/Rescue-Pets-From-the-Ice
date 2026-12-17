-- Spec for the debug menu's Video section (helpers for recording the game page's video): the camera moves
-- (src/replicated/VideoPaths.luau) and VideoService (src/server/VideoService.luau) against fake systems: the giants,
-- the forced block, and everything put back before the final save. The actions themselves are checked in
-- tests/Debug.spec.luau. Run: python tools/run_specs.py Video
return function(sources)
	local passed = 0
	local function check(condition, message)
		assert(condition, "FAILED: " .. message)
		passed += 1
	end

	local CreatureConfig = assert(loadstring(sources.CreatureConfig))()
	local VideoPaths = assert(loadstring(sources.VideoPaths))()
	local VideoShots = assert(loadstring(sources.VideoShots))()
	local BuildingConfig = assert(loadstring(sources.BuildingConfig))()

	-- The camera moves -----------------------------------------------------------------------------
	check(#VideoPaths.Moves == 3, "three camera moves: the orbit, the push-in and the fly-over")
	for _, id in { "OrbitPlot", "PushIn", "PlazaFlyOver" } do
		check(VideoPaths.Get(id) ~= nil and VideoPaths.Get(id).Seconds >= 5, id .. " exists and takes a few seconds at least")
	end
	check(VideoPaths.Ease(0) == 0 and VideoPaths.Ease(1) == 1 and VideoPaths.Ease(-1) == 0 and VideoPaths.Ease(2) == 1, "the easing starts at 0 and ends at 1")
	local last = 0
	for step = 1, 100 do
		local e = VideoPaths.Ease(step / 100)
		check(e >= last, "the easing never goes back")
		last = e
	end
	check(VideoPaths.Ease(0.01) < 0.001 and VideoPaths.Ease(0.99) > 0.999, "...and starts and stops gently")
	local places = { Block = Vector3.new(100, 12, 40), Front = Vector3.new(-1, 0, 0), Plaza = Vector3.new(0, 4, 0), Ground = 4, StartYaw = 0.5 }
	for _, move in VideoPaths.Moves do
		local before = nil
		for step = 0, 200 do
			local position, lookAt = VideoPaths.At(move.Id, step / 200, places)
			check(position.Y > places.Ground + 3, `{move.Id}: the camera stays above the ground`)
			check((position - lookAt).Magnitude > 5, `{move.Id}: it never sits on what it looks at`)
			if before then
				check((position - before).Magnitude < 4, `{move.Id}: no jump between two frames (at 200 steps)`)
			end
			before = position
		end
	end
	local a = VideoPaths.At("OrbitPlot", 0, places)
	local b = VideoPaths.At("OrbitPlot", 1, places)
	local half = VideoPaths.At("OrbitPlot", 0.5, places)
	check((a - b).Magnitude < 0.01, "the orbit goes once round and ends where it started")
	check(math.abs(Vector3.new(half.X - 100, 0, half.Z - 40).Magnitude - 52) < 0.01 and (half - a).Magnitude > 90, "...52 studs out from the block, across from its start halfway")
	local from = VideoPaths.At("PushIn", 0, places)
	local to = VideoPaths.At("PushIn", 1, places)
	check((to - places.Block).Magnitude < (from - places.Block).Magnitude - 20, "the push-in ends much nearer the ice")
	check(from.X < places.Block.X and to.X < places.Block.X, "...from the plot's open front (the plaza's side)")
	local over0 = VideoPaths.At("PlazaFlyOver", 0, places)
	local over1 = VideoPaths.At("PlazaFlyOver", 1, places)
	check(over0.Y > 30 and over1.Y > 30 and (over0 - over1).Magnitude > 150, "the fly-over crosses the plaza high up")

	-- VideoService, against fakes ------------------------------------------------------------------
	local data
	local function freshData()
		return {
			Crystals = 500, BlockLevel = 42, Rebirths = 0,
			Pets = { { Uid = "p1", CreatureId = "SnowBunny", Golden = false }, { Uid = "p2", CreatureId = "AuroraFox", Golden = false } },
			Equipped = { "p1" },
			BookSeen = { SnowBunny = 2, AuroraFox = 1 }, BookNew = {},
			CurrentBlock = { CreatureId = "SnowBunny", HpLeft = 77 },
			Buildings = { IcePickPost = 100, SunMirrorTower = 100 }, Upgrades = { "Tool2", "Tool3" },
			Settings = { AutoEquip = false }, MaxLayerOpened = 5, LuckPotion = 600,
			Receipts = {}, Codes = {},
		}
	end
	data = freshData()
	local beforeClose = nil
	local overrides, published, forced, rerolls = {}, 0, nil, 0
	local rolledOn = nil
	local slotsFromPasses = 0
	local forcedVariant, held, lookSet, toolTier, dummies, sentHome = nil, false, nil, nil, false, 0
	local wanderersPublished = 0
	local fakes = {
		PlayerData = {
			Edit = function()
				return data
			end,
			MarkImportant = function() end,
			BeforeClose = function(callback)
				beforeClose = callback
			end,
		},
		PetService = {
			Slots = function()
				return 1 + slotsFromPasses
			end,
			Publish = function()
				published += 1
			end,
		},
		GamePasses = { SetStudioOverride = function(_, key, on)
			overrides[key] = on
			slotsFromPasses += if key == "ExtraPetSlot" then 1 else 2
		end },
		IceBlockService = {
			ForceNextCreature = function(_, id)
				forced = id
			end,
			Reroll = function()
				rerolls += 1
				data.CurrentBlock = { CreatureId = forced, HpLeft = 1e9, Variant = forcedVariant }
			end,
			ForceNextVariant = function(_, variant)
				forcedVariant = variant
			end,
			ForceNextTitle = function() end,
			CanShatter = function()
				return true
			end,
			Damage = function(_, _, amount, source)
				if source == "Buildings" and data.CurrentBlock.HpLeft <= amount then
					data.CurrentBlock.HpLeft = 1
					held = true
				end
				return amount
			end,
			Refresh = function() end,
		},
		LuckService = { Refresh = function() end },
		LightingService = { SetLook = function(look)
			lookSet = look
			return true
		end },
		PickService = { SetTier = function(_, tier)
			toolTier = tier
			return true
		end, Refresh = function() end },
		RankService = { Refresh = function() end },
		-- (two of the economy sim's saves, as tools/economy_sim.py --states writes them)
		VideoStates = {
			["60"] = { HpShare = 0.6, Run = 1, RunSeconds = 60, Save = { BlockLevel = 4, Rebirths = 0, FrostCores = 0,
				MaxLayerOpened = 5, Crystals = 12, CrystalsThisRun = 99, Buildings = { IcePickPost = 4, HeatLamp = 6 },
				Upgrades = { "Tool2" }, Pets = { { Uid = "1", CreatureId = "SnowBunny", Golden = false } }, Equipped = { "1" },
				BookSeen = { SnowBunny = 1 }, BookGolden = {} } },
			["7200"] = { HpShare = 0.3, Run = 5, RunSeconds = 100, Save = { BlockLevel = 42, Rebirths = 4, FrostCores = 176,
				MaxLayerOpened = 6, Crystals = 5e12, CrystalsThisRun = 1e13, Buildings = { IcePickPost = 81, SunMirrorTower = 47 },
				Upgrades = { "Tool2", "Tool16" }, Pets = { { Uid = "1", CreatureId = "SnowBunny", Golden = false }, { Uid = "2", CreatureId = "PenguinChick", Golden = false } },
				Equipped = { "1", "2" }, BookSeen = { SnowBunny = 9, PenguinChick = 3 }, BookGolden = {} } },
		},
		PlotService = {
			ClearDummies = function()
				dummies = false
				return 0
			end,
			FillDummies = function()
				dummies = true
				return 7
			end,
			RefreshBuildings = function() end,
			SendHome = function()
				sentHome += 1
				return true
			end,
		},
		WorldDressing = { PlotPets = { Publish = function()
			wanderersPublished += 1
		end } },
	}
	fakes.PlayerData.Publish = function() end
	local fired = {}
	local replicated = {
		CreatureConfig = CreatureConfig,
		VideoPaths = VideoPaths,
		VideoShots = VideoShots,
		BuildingConfig = BuildingConfig,
		LayerConfig = { Layers = { {}, {}, {}, {}, {}, {} }, BlockHp = function(level)
			return level * 1000
		end, LayerForLevel = function(_, maxLayerOpened)
			return { Number = maxLayerOpened }
		end },
		-- (a state shot's block: a normal roll of its layer; here the layer's last creature)
		BlockRules = { RollCreature = function(layerNumber)
			rolledOn = layerNumber
			local pool = CreatureConfig.PoolForLayer(layerNumber)
			return pool[#pool]
		end },
		-- (the shots' saves are first runs: no head start, a block's full HP)
		EconomyRules = { BlockHp = function(data, level)
			return (level or data.BlockLevel) * 1000
		end },
		MonetizationConfig = { GetPass = function(key)
			return { Key = key }
		end },
		GameEvent = { FireClient = function(_, player, kind, payload)
			table.insert(fired, { player = player, kind = kind, payload = payload })
		end },
	}
	local uidCount = 0
	local chunk = assert(loadstring(sources.VideoService, "VideoService"))
	setfenv(chunk, setmetatable({
		game = { GetService = function(_, name)
			if name == "HttpService" then
				return { GenerateGUID = function()
					uidCount += 1
					return "video" .. uidCount
				end }
			elseif name == "ReplicatedStorage" then
				return replicated
			elseif name == "Workspace" then
				return { GetServerTimeNow = function()
					return 1000
				end }
			end
			error("unexpected service " .. tostring(name))
		end },
		script = { Parent = fakes },
		require = function(module)
			return module
		end,
	}, { __index = getfenv() }))
	local VideoService = chunk()
	local me = { Name = "Tester", UserId = 1 }
	check(beforeClose ~= nil, "VideoService puts its changes back before the final save (PlayerData.BeforeClose)")

	-- the giants
	local message = VideoService.EquipGiants(me)
	check(message ~= nil and #data.Equipped == 4, "Equip all four giants: four pets out")
	local equippedIds = {}
	for _, uid in data.Equipped do
		for _, pet in data.Pets do
			if pet.Uid == uid then
				equippedIds[pet.CreatureId] = true
			end
		end
	end
	check(equippedIds.FrostDragonHatchling and equippedIds.SnowPhoenix and equippedIds.AuroraFox and equippedIds.SpiritWhale, "...the Wyrm, the Phoenix, the Kitsune and the Titan")
	check(table.find(data.Equipped, "p2") ~= nil, "...an owned giant is used, not a copy")
	check(#data.Pets == 5, "...the three missing ones are added")
	check(data.BookSeen.SnowPhoenix == nil and #data.BookNew == 0, "...without touching the Book (no Book moment in the video)")
	check(overrides.ExtraPetSlot == true and overrides.PetSquad == true, "...with the two pet-slot passes for this session when slots are short")
	check(published >= 1, "...and everyone's followers are told")
	-- the block
	message = VideoService.PutBlock(me, "Legendary")
	check(message ~= nil and rerolls == 1 and CreatureConfig.Get(forced).Rarity == "Legendary", "Put a Legendary block: one of the Legendary creatures, rolled now")
	VideoService.PutBlock(me, "Mythic")
	check(CreatureConfig.Get(forced).Rarity == "Mythic", "...or a Mythic one")
	local none, problem = VideoService.PutBlock(me, "Shiny")
	check(none == nil and problem ~= nil, "an unknown rarity is refused")
	-- the play goes on: crystals spent, a rescue's pet, a receipt
	data.Crystals = 5
	table.insert(data.Pets, { Uid = "rescued", CreatureId = "MiniYeti", Golden = false })
	data.BookSeen.MiniYeti = 1
	table.insert(data.Receipts, { Id = "r1" })
	data.NewField = true
	-- leaving Play: everything is put back, the receipt stays
	beforeClose(me, data)
	check(data.Crystals == 500 and data.BlockLevel == 42, "leaving Play puts the crystals and the level back")
	check(#data.Pets == 2 and data.Pets[1].Uid == "p1" and data.Pets[2].Uid == "p2", "...the pets (the giants and the rescue's pet gone)")
	check(#data.Equipped == 1 and data.Equipped[1] == "p1", "...what was equipped")
	check(data.CurrentBlock.CreatureId == "SnowBunny" and data.CurrentBlock.HpLeft == 77, "...the block that was on the plot")
	check(data.BookSeen.MiniYeti == nil, "...the Book")
	check(data.NewField == nil, "...and clears anything that wasn't there")
	check(#data.Receipts == 1, "...but never a Robux receipt")
	-- only once per Play, and nothing to put back without a Video action
	local untouched = freshData()
	beforeClose({ Name = "Other", UserId = 2 }, untouched)
	check(untouched.Crystals == 500 and #untouched.Pets == 2, "a player who used no Video action keeps their save as it is")
	data = freshData()
	check(VideoService.Snapshot(me), "a new snapshot after the last one was put back")
	data.Crystals = 1
	check(VideoService.Snapshot(me), "...taking it again keeps the first one")
	beforeClose(me, data)
	check(data.Crystals == 500, "...so leaving puts back the save as it was before the first Video action")

	-- a full inventory: the giants still fit, a small pet set aside for the session
	data = freshData()
	for index = 1, 53 do
		table.insert(data.Pets, { Uid = "small" .. index, CreatureId = "PenguinChick", Golden = false })
	end
	VideoService.EquipGiants(me)
	check(#data.Pets == 55, "with a full inventory, adding the giants never takes the pets over the cap (55)")
	beforeClose(me, data)
	check(#data.Pets == 55 and data.Pets[55].Uid == "small53", "...and leaving puts the set-aside pets back")

	-- The storyboard (VideoShots) ----------------------------------------------------------------------
	check(#VideoShots.Shots == 13, "eight storyboard shots and five TikTok shots")
	check(VideoShots.FlashAt < 0 and VideoShots.FlashAt > -VideoShots.Handle - 0.5 and VideoShots.FlashAt + VideoShots.FlashSeconds < -VideoShots.Handle + 0.5,
		"the sync flash comes in the head handle, before the frames the edit may use")
	check(VideoShots.Countdown == 3 and VideoShots.Handle >= 2 and VideoShots.Tail >= 2, "a 3-second countdown and 2 s handles")
	local shotPlaces = { Block = Vector3.new(0, 9, 0), BlockSize = Vector3.new(12, 12, 12), Pads = {}, Walker = Vector3.new(-40, 3, 26), Heading = Vector3.new(1, 0, 0),
		Pet = Vector3.new(-30, 9, 34), PetSize = Vector3.new(14, 17, 10), PetLook = Vector3.new(-1, 0, 1).Unit }
	for _, building in BuildingConfig.Buildings do
		shotPlaces.Pads[building.Id] = Vector3.new(building.Pad.X, 0, building.Pad.Z)
	end
	for n, shot in VideoShots.Shots do
		check(type(shot.Label) == "string" and string.match(shot.Label, "^%d+") == tostring(n), `shot {n} is labelled with its number`)
		check(shot.Hud == "Hide" or shot.Hud == "Game" or shot.Hud == "Moments" or shot.Hud == "Reveal" or (shot.Hud == "Window" and type(shot.Window) == "string"),
			`shot {n}: a known HUD mode`)
		check(shot.Frame == nil or shot.Frame == "Portrait" or shot.Frame == "Landscape", `shot {n}: a known frame`)
		if shot.Creature then
			check(CreatureConfig.Get(shot.Creature) ~= nil, `shot {n}: its creature exists ({shot.Creature})`)
		end
		local cuts = {}
		for _, t in shot.Cuts or {} do
			cuts[t] = true
		end
		for _, step in shot.Steps or {} do
			cuts[step[1]] = true
		end
		local before = nil
		for step = 0, 300 do
			local t = -VideoShots.Handle + (shot.Seconds + VideoShots.Handle + VideoShots.Tail) * step / 300
			local position, lookAt = VideoShots.Camera(n, t, shotPlaces)
			if n == 6 or shot.GameCamera then
				check(position == nil, `shot {n} uses the game's own camera`)
				break
			end
			check(position.Y > 1 and (position - lookAt).Magnitude > 4, `shot {n}: the camera is above the ground and off what it looks at`)
			local crossedCut = false
			for cut in cuts do
				if before and t >= cut and t - (shot.Seconds + VideoShots.Handle + VideoShots.Tail) / 300 < cut then
					crossedCut = true
				end
			end
			if before and not crossedCut then
				check((position - before).Magnitude < 1.5, `shot {n}: no jump between two frames except at a cut`)
			end
			before = position
		end
	end
	check(VideoShots.Get(6).Creature == "SpiritWhale" and VideoShots.Get(6).Variant == "Aurora" and VideoShots.Get(6).Await, "shot 6: a held Aurora Glacier Titan, broken by a real tap")
	-- the TikTok shots
	local pull = VideoShots.Get(9)
	check(pull.Creature == "SpiritWhale" and pull.Variant == "Aurora" and pull.Await and #pull.Taps == 1 and pull.Hud == "Reveal",
		"TikTok 1: a held Aurora Glacier Titan broken by a real tap, only the reveal's overlay on screen")
	check(VideoShots.Get(10).OpenLuck == "Variants" and VideoShots.Get(10).Window == "LuckWindow", "TikTok 2: the Luck window on its VARIANTS tab")
	check(VideoShots.Get(11).ShowPet.Variant == "AbsoluteZero" and CreatureConfig.Get(VideoShots.Get(11).ShowPet.Creature) ~= nil, "TikTok 2: an Absolute Zero pet to show")
	check(VideoShots.Get(12).State ~= nil and VideoShots.Get(13).State ~= nil and VideoShots.Get(12).State ~= VideoShots.Get(13).State,
		"TikTok 3: two of the economy sim's saves")
	for step = 0, 20 do
		local t = -VideoShots.Handle + (VideoShots.Get(12).Seconds + VideoShots.Handle + VideoShots.Tail) * step / 20
		local a, aLook = VideoShots.Camera(12, t, shotPlaces)
		local b, bLook = VideoShots.Camera(13, t, shotPlaces)
		check(a == b and aLook == bLook, "TikTok 3: the same camera for the before and the after")
	end
	local streakTaps, steady = VideoShots.Get(2).Taps, true
	for i = 2, #streakTaps do
		steady = steady and streakTaps[i] - streakTaps[i - 1] > 0.1 and streakTaps[i] - streakTaps[i - 1] < 0.5
	end
	check(#streakTaps == 32 and steady and VideoShots.Get(2).Tool == 16,
		"shot 2: one whole Rhythm Streak cycle (32 taps, never a gap that breaks it, never over 10 a second) with the Comet Hammer")
	check(VideoShots.Get(3).Reveal == "Full" and VideoShots.Get(3).Await and CreatureConfig.Get(VideoShots.Get(3).Creature).Rarity == "Common",
		"shot 3: a held Common's full roulette (every step's title under its 1 in X, the ladder's climb)")
	for n, shot in VideoShots.Shots do
		for _, cue in shot.Attacks or {} do
			check(BuildingConfig.Get(cue[2]) ~= nil and cue[1] >= 0 and cue[1] < shot.Seconds, `shot {n}: its attack cue names a building and falls inside the shot`)
		end
	end
	check(#(VideoShots.Get(4).Attacks or {}) == #VideoShots.Get(4).Steps and VideoShots.Get(4).Creature ~= nil,
		"shot 4: the post pecks a block at every tier it reaches")
	for i, cue in VideoShots.Get(4).Attacks do
		local after, before = VideoShots.Get(4).Steps[i][1], VideoShots.Get(4).Steps[i + 1] and VideoShots.Get(4).Steps[i + 1][1] or math.huge
		check(cue[1] > after and cue[1] + 0.4 < before, "...each peck after its evolution, landing before the next one")
	end

	data = freshData()
	me.Character = {} -- (a shot needs a character)
	message = VideoService.Shot(me, 6)
	check(message ~= nil and forced == "SpiritWhale" and forcedVariant == "Aurora" and held, "shot 6 is set up: the Titan with its Aurora variant, held for the tap")
	check(data.BlockLevel == 400 and data.MaxLayerOpened == 6 and lookSet == "PinkDusk" and sentHome >= 1, "...in the Frozen Core, at dusk, at home")
	check(data.LuckPotion == 0, "...with no paid boost's timer on screen (the Luck Potion used up for the session)")
	check(#data.Pets == 1 and data.Pets[1].Uid == "p1" and wanderersPublished >= 1,
		"...and no pets wandering the plot: the pets not equipped set aside for the session, the plot's list published at once")
	check(fired[#fired].kind == "VideoShot" and fired[#fired].payload.Shot == 6 and fired[#fired].payload.StartsAt == 1003, "...and it starts on your client 3 s later")
	VideoService.Shot(me, 4)
	check(next(data.Buildings) == nil, "shot 4: an empty plot for the Ice Pick Post to rise in")
	VideoService.Shot(me, 2)
	check(data.Buildings.IcePickPost == 100 and data.Buildings.SunMirrorTower == 100 and toolTier == 16, "shot 2: the save's own buildings back, the Comet Hammer in hand")
	VideoService.Shot(me, 3)
	check(#data.Equipped == 2 and data.Settings.AutoEquip and data.BookSeen.SnowBunny >= 1, "shot 3: two small pets out, room for the rescued one to join")
	VideoService.Shot(me, 7)
	check(dummies and #data.Equipped == 4 and lookSet == "Night", "shot 7: night, the four giants, the other plots filled")
	VideoService.Shot(me, 1)
	check(not dummies, "...and the next shot frees those plots again")
	VideoService.Shot(me, 13)
	check(data.BlockLevel == 42 and data.Rebirths == 4 and data.FrostCores == 176 and data.Buildings.SunMirrorTower == 47 and #data.Pets == 2
		and #data.Equipped == 2 and table.find(data.Upgrades, "Tool16") ~= nil, "TikTok 3's after: the sim's hour-2 save in place (level, rank, buildings, pets, tools)")
	check(data.CurrentBlock ~= nil and math.abs(data.CurrentBlock.HpLeft - 0.3 * 42 * 1000) < 1, "...its block at the sim's HP share")
	check(rolledOn == 6 and CreatureConfig.Get(forced) ~= nil and CreatureConfig.Get(forced).Holiday == nil,
		"...its block a normal roll of its own layer, never wrapped as a Present (the sim plays no Christmas event)")
	VideoService.Shot(me, 12)
	check(data.BlockLevel == 4 and data.Rebirths == 0 and data.Buildings.IcePickPost == 4 and data.Buildings.SunMirrorTower == nil and #data.Pets == 1
		and table.find(data.Upgrades, "Tool16") == nil, "...and the before: the minute-1 save, nothing of the other left")
	check(VideoService.Shot(me, 99) == nil, "an unknown shot is refused")
	beforeClose(me, data)
	check(data.Crystals == 500 and data.BlockLevel == 42 and #data.Pets == 2 and data.Buildings.IcePickPost == 100 and data.LuckPotion == 600,
		"leaving Play puts the save back after the shots too (the Luck Potion's time included)")

	-- the HUD and the camera reach the player's client
	VideoService.Hud(me, false)
	check(fired[#fired].kind == "VideoHud" and fired[#fired].payload.Show == false and fired[#fired].player == me, "Hide the HUD tells your client")
	check(VideoService.Camera(me, "OrbitPlot", 12) ~= nil and fired[#fired].kind == "VideoCamera" and fired[#fired].payload.Seconds == 12, "a camera move tells your client, with its length")
	check(VideoService.Camera(me, "Stop") ~= nil and fired[#fired].payload.Move == "Stop", "...and Stop ends one")
	check(VideoService.Camera(me, "Spin") == nil, "an unknown move is refused")

	return passed
end
