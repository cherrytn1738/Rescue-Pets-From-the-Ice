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
			Receipts = {}, Codes = {},
		}
	end
	data = freshData()
	local beforeClose = nil
	local overrides, published, forced, rerolls = {}, 0, nil, 0
	local slotsFromPasses = 0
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
				data.CurrentBlock = { CreatureId = forced, HpLeft = 1e9 }
			end,
		},
	}
	local fired = {}
	local replicated = {
		CreatureConfig = CreatureConfig,
		VideoPaths = VideoPaths,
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

	-- the HUD and the camera reach the player's client
	VideoService.Hud(me, false)
	check(fired[#fired].kind == "VideoHud" and fired[#fired].payload.Show == false and fired[#fired].player == me, "Hide the HUD tells your client")
	check(VideoService.Camera(me, "OrbitPlot", 12) ~= nil and fired[#fired].kind == "VideoCamera" and fired[#fired].payload.Seconds == 12, "a camera move tells your client, with its length")
	check(VideoService.Camera(me, "Stop") ~= nil and fired[#fired].payload.Move == "Stop", "...and Stop ends one")
	check(VideoService.Camera(me, "Spin") == nil, "an unknown move is refused")

	return passed
end
