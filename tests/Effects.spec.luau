-- Effects spec: EffectsConfig against the models (every attachment it names exists on its station in
-- BuildingModels, generated from the Blender pipeline), against the doc ("Effects and auras"), and the
-- performance rules (EffectsRules). Run: python tools/run_specs.py Effects
return function(sources)
	local passed = 0
	local function check(condition, message)
		assert(condition, "FAILED: " .. message)
		passed += 1
	end

	local modules = {}
	local function loadPure(name)
		local chunk = assert(loadstring(sources[name], name))
		setfenv(chunk, setmetatable({
			game = { GetService = function()
				return modules
			end },
			script = { Parent = modules },
			require = function(module)
				return module
			end,
		}, { __index = getfenv(1) }))
		modules[name] = chunk()
		return modules[name]
	end
	for _, name in { "BuildingConfig", "EffectsConfig", "EffectsRules", "BuildingModels" } do
		loadPure(name)
	end
	local BuildingConfig, Effects, Rules, Models = modules.BuildingConfig, modules.EffectsConfig, modules.EffectsRules, modules.BuildingModels
	local text = sources["GAME_DESIGN.md"]

	-- Every attachment named for every building, tier and the Masterwork exists on that station.
	for _, building in BuildingConfig.Buildings do
		local model = Models.Buildings[building.Id]
		check(model ~= nil, building.Id .. " has its station models (BuildingModels)")
		for tier = 1, 5 do
			local station = model[tier]
			check(station ~= nil, `{building.Id} tier {tier} is built`)
			check(station.FitsPad, `{building.Id} tier {tier} fits its {building.Pad.Size}-stud pad`)
			local set = Effects.For(building.Id, tier, tier == 5)
			for _, group in { set.Ambient, set.Hit, set.Lights } do
				for _, effect in group do
					check(station.Attachments[effect.Attachment] ~= nil, `{building.Id} tier {tier}: {effect.Name} on {effect.Attachment}, which the model has`)
				end
			end
			for _, beam in set.Beams do
				check(station.Attachments[beam.From] ~= nil and station.Attachments[beam.To] ~= nil, `{building.Id} tier {tier}: beam {beam.Name} from {beam.From} to {beam.To}`)
			end
			check(#set.Lights <= Effects.Rules.MaxLightsPerBuilding, `{building.Id} tier {tier}: at most 2 lights`)
			check((set.Ring ~= nil) == (tier == 5), `{building.Id} tier {tier}: a ground ring only on the Legendary`)
			if set.Ring then
				check(station.Attachments[set.Ring.Spec.Attachment] ~= nil, `{building.Id} Legendary: its ground ring's {set.Ring.Spec.Attachment} point exists`)
			end
			for _, group in { set.Ambient, set.Hit } do
				for _, emitter in group do
					check(Effects.TextureFiles[emitter.Texture] ~= nil, `{emitter.Name} uses a shared texture ({emitter.Texture})`)
					check(type(emitter.Lifetime) == "table" and type(emitter.Size) == "table" and type(emitter.Color) == "table", `{emitter.Name} has lifetimes, sizes and colours`)
				end
			end
		end
		local signature = Effects.Signatures[building.Id]
		check((signature ~= nil and #signature >= 2) ~= (BuildingConfig.DarkTowers[building.Id] == true),
			building.Name .. " (" .. building.LegendaryForm .. ") has a signature aura, or the dark tower's set instead")
		check(Effects.BuildingColours[building.Id] ~= nil, building.Name .. " has an aura colour")
	end

	-- The dark towers (the Legendary tier, docs/GAME_DESIGN.md): their own set, one real light, the storm on points the
	-- model has, and as tall as the doc's height table.
	local dark = Effects.DarkTower
	check(dark ~= nil and string.find(text, "at most one real light", 1, true) ~= nil, "a dark tower has at most one real light (doc)")
	local rows = { Back = BuildingConfig.TierHeights.Back[5], Side = BuildingConfig.TierHeights.Side[5], Front = BuildingConfig.TierHeights.Front[5] }
	check(rows.Back == 80 and rows.Side == 60 and rows.Front == 40, "Legendary heights: back pads 80, side pads 60, front pads 40")
	local darkCount = 0
	for id in BuildingConfig.DarkTowers do
		darkCount += 1
		local building = BuildingConfig.Get(id)
		local station = Models.Buildings[id] and Models.Buildings[id][5]
		check(building ~= nil and station ~= nil, `{id}: a dark tower is a real building with a Legendary model`)
		for _, masterwork in { false, true } do
			local set = Effects.For(id, 5, masterwork)
			check(set.Dark == dark and #set.Lights == 1, `{id}: the dark set, one real light (Masterwork {masterwork})`)
			local accent = dark.Accents[id]
			check(accent ~= nil and set.Accent == accent, `{id}: the set carries the tower's own accent`)
			check(#set.Beams == 0 and set.Ring ~= nil and set.Ring.Color == accent.Main and set.Lights[1].Color == accent.Main,
				`{id}: no beams of its own, a ground ring and a light in its accent`)
			for _, list in { set.Ambient, set.Hit } do
				for _, emitter in list do
					if emitter.Name == "VoidMotes" or emitter.Name == "VoidBurst" then
						check(emitter.Color[1] == accent.Light and emitter.Color[2] == accent.Main, `{id}: {emitter.Name} in its accent`)
					elseif string.find(emitter.Name, "StormClouds", 1, true) then
						check(emitter.Color[1].B > emitter.Color[1].R and emitter.Color[1].R < 0.3, `{id}: {emitter.Name} stay dark purple on every tower`)
					end
				end
			end
		end
		local accent = dark.Accents[id]
		check(typeof(accent.Main) == "Color3" and typeof(accent.Light) == "Color3" and typeof(accent.Deep) == "Color3"
			and type(accent.Name) == "string" and string.find(text, accent.Name, 1, true) ~= nil, `{id}: an accent ({accent.Name}) with Main, Light and Deep, in the doc`)
		check(#Effects.For(id, 5, true).Ambient > #Effects.For(id, 5, false).Ambient, `{id}: a Masterwork's storm is stronger`)
		for _, name in { dark.Lightning.Attachment, dark.Light.Attachment, "Shards", "Top", "Aura" } do
			check(station.Attachments[name] ~= nil, `{id}: the tower has its {name} point`)
		end
		local height = station.Height
		check(height == rows.Back or height == rows.Side or height == rows.Front, `{id}: {height} studs, a Legendary height from the doc's table`)
		check(Effects.For(id, 4).Dark == nil, `{id}: tiers 1-4 keep their own effects`)
	end
	check(darkCount == #BuildingConfig.Buildings, "every building's Legendary is a dark tower")
	-- the eight accents are told apart from across the map: their main colours' hues at least 15 degrees apart (the
	-- Shadow Forge's molten orange and the Eclipse's gold the closest pair)
	local hues = {}
	for id, accent in dark.Accents do
		local h = accent.Main:ToHSV()
		table.insert(hues, { id = id, h = h * 360 })
	end
	check(#hues == darkCount, "an accent for every dark tower")
	for i = 1, #hues do
		for j = i + 1, #hues do
			local d = math.abs(hues[i].h - hues[j].h)
			d = math.min(d, 360 - d)
			check(d >= 15, `{hues[i].id} and {hues[j].id}: accent hues {math.floor(d)} degrees apart`)
		end
	end
	check(dark.TallestOnly == true and string.find(text, "only its tallest tower", 1, true) ~= nil,
		"a maxed plot's lightning and sky beam: its tallest tower only (doc)")
	-- the storm swirls below each crown, never over it (the Eclipse Tower's sun stays clear)
	for _, list in { dark.Ambient, dark.MasterworkAmbient } do
		for _, emitter in list do
			if emitter.Lifts then
				local highest = -math.huge
				for _, lift in emitter.Lifts do
					highest = math.max(highest, lift)
				end
				check(emitter.Attachment == "Storm" and highest < 0, `{emitter.Name}: hangs down from the Storm point, under the crown`)
			end
		end
	end
	for id in BuildingConfig.DarkTowers do
		local atts = Models.Buildings[id][5].Attachments
		check(atts.Storm.Position.Y < atts.Crown.Position.Y and atts.Crown.Position.Y < atts.Top.Position.Y + 0.01,
			`{id}: the storm point is below the crown, the crown below the top`)
	end
	local eclipse = dark.Coronas.SunMirrorTower
	local rings = 0
	for _, layer in eclipse.Layers do
		rings += if layer.Texture == "Corona" and Effects.TextureFiles.Corona and layer.Brightness > 1 then 1 else 0
	end
	check(#eclipse.Layers >= 2 and rings == #eclipse.Layers, "the eclipse's corona: fiery rings round the sun (the Corona texture), bright enough to glow at night")
	check(Models.Buildings.SunMirrorTower[5].Height == rows.Back and Models.Buildings.IcePickPost[5].Height == rows.Front,
		"the Eclipse Tower (back pad) is 80 studs, the Shadow Spire (front pad) 40")
	check(dark.SkyBeam.Height >= 150 and dark.SkyBeam.Transparency[1] >= 0.4, "a faint beam into the sky, tall enough to show from the plaza")
	for _, list in { dark.Ambient, dark.MasterworkAmbient } do
		for _, emitter in list do
			if emitter.Radii or emitter.Lifts then
				check(emitter.Orbit and #emitter.Radii == 6 and #emitter.Lifts == 6, `{emitter.Name}: a helix gives each of the 6 orbit points a radius and a height`)
			end
		end
	end
	for id, corona in dark.Coronas do
		check(BuildingConfig.DarkTowers[id] and Models.Buildings[id][5].Attachments[corona.Attachment] ~= nil and #corona.Layers >= 1,
			`{id}: its corona sits on its {corona.Attachment} point`)
	end
	local rise = dark.Rise
	local lastStrike = 0
	for _, at in rise.Strikes do
		lastStrike = math.max(lastStrike, at)
	end
	check(#rise.Strikes >= 2 and lastStrike < rise.EruptAt and rise.Lift >= rise.EruptAt + rise.EruptSeconds,
		"the tier-5 moment: lightning strikes the pad, then the tower erupts, then the sky lightens")

	-- The tier layers follow the doc's table.
	check(#Effects.For("IceDrill", 1).Ambient == 0 and Effects.For("IceDrill", 1).Hit[1].Name == "Dust", "Scrappy: no ambient effects, a puff of dust on hits")
	local workshop = Effects.For("IceDrill", 2)
	check(workshop.Ambient[1].Name == "Steam" and workshop.Lights[1].Name == "Lantern", "Workshop: steam puffs and a warm lantern light")
	local names = {}
	for _, emitter in Effects.For("IceDrill", 4).Ambient do
		names[emitter.Name] = true
	end
	check(names.ColdMist and names.IceSparkles and names.AuraRing and names.Motes and names.Runes, "Enchanted keeps Frost-tech's mist and sparkles and adds the aura ring, motes and runes")
	local master = Effects.For("IceDrill", 5, true)
	local hasGold = false
	for _, emitter in master.Ambient do
		hasGold = hasGold or emitter.Name == "GoldAura"
	end
	check(hasGold, "a Masterwork adds a golden sparkle aura")

	-- Performance rules (the doc's numbers).
	check(string.find(text, "half rate within 60 studs and none beyond", 1, true) and Effects.Rules.OtherPlotDistance == 60 and Effects.Rules.OtherPlotRate == 0.5, "other plots: half rate within 60 studs")
	local upgradesNear = tonumber(string.match(text, "show their upgrade parts only within (%d+) studs of you"))
	check(upgradesNear ~= nil and Effects.Rules.UpgradesDistance == upgradesNear, "other players' upgrade parts: within the doc's distance (" .. tostring(upgradesNear) .. ")")
	check(string.find(text, "At most 2 lights per building", 1, true) and Effects.Rules.MaxLightsPerBuilding == 2, "at most 2 lights per building")
	check(Rules.AmbientScale(true, 500, false) == 1, "your own plot: everything")
	check(Rules.AmbientScale(false, 59, false) == 0.5 and Rules.AmbientScale(false, 61, false) == 0, "another plot: half within 60 studs, none beyond")
	check(Rules.AmbientScale(true, 0, true) == 0.5, "reduced effects halve ambient particles")
	local near = Effects.Rules.UpgradesDistance
	check(Rules.ShowUpgrades(true, 500, true) and Rules.ShowUpgrades(false, near - 1, false) and not Rules.ShowUpgrades(false, near + 1, false)
		and not Rules.ShowUpgrades(false, 10, true), "upgrade parts: your own always, another player's near you only and never with reduced effects")
	local farLine, reducedFarLine, farBack = string.match(text, "further than (%d+) studs from the camera show their far version.-%((%d+) studs with reduced effects; back to full detail (%d+) studs nearer")
	check(farLine and tonumber(farLine) == Effects.Rules.FarDistance and tonumber(reducedFarLine) == Effects.Rules.ReducedFarDistance
		and tonumber(farBack) == Effects.Rules.FarHysteresis, "far stations: the doc's distances (" .. tostring(farLine) .. ", " .. tostring(reducedFarLine) .. ", " .. tostring(farBack) .. ")")
	local line, back = Effects.Rules.FarDistance, Effects.Rules.FarDistance - Effects.Rules.FarHysteresis
	check(not Rules.ShowFar(true, 5000, false, false) and not Rules.ShowFar(true, 5000, true, true), "your own plot: never the far version")
	check(not Rules.ShowFar(false, line - 1, false, false) and Rules.ShowFar(false, line + 1, false, false), "another plot: the far version beyond the line")
	check(Rules.ShowFar(false, back + 1, true, false) and not Rules.ShowFar(false, back - 1, true, false), "...and back to full detail only well inside it (no flicker on the line)")
	check(Rules.ShowFar(false, Effects.Rules.ReducedFarDistance + 1, false, true) and not Rules.ShowFar(false, Effects.Rules.ReducedFarDistance + 1, false, false),
		"reduced effects: the far version sooner")
	check(Effects.Rules.FarDistance > Effects.Rules.UpgradesDistance, "the far version only where upgrade parts are already hidden")
	check(not Rules.HitsAllowed(true, 0, true) and Rules.HitsAllowed(true, 0, false) and not Rules.HitsAllowed(false, 80, false), "reduced effects: no hit effects; none on far plots")
	check(Rules.TierFor(0) == 0 and Rules.TierFor(1) == 1 and Rules.TierFor(24) == 2 and Rules.TierFor(25) == 3 and Rules.TierFor(100) == 5, "tiers at 1, 10, 25, 50, 100 owned")
	check(Rules.HitInterval(1) > Rules.HitInterval(50) and Rules.HitInterval(100) >= Effects.Rules.HitIntervalSeconds[2], "more copies hit faster, up to a cap")
	local bucket = Rules.NewHitBucket(8)
	local taken = 0
	for step = 0, 99 do
		if bucket:Take(step * 0.01) then
			taken += 1
		end
	end
	check(taken <= 8 + 8 + 1, "the hit cap holds: about 8 a second")

	-- The particle textures the doc names.
	for _, key in { "SoftGlow", "Sparkle", "Snowflake", "Ember", "SmokePuff", "Star", "WaterDroplet", "Rune1" } do
		check(Effects.TextureFiles[key] ~= nil, "the shared texture " .. key)
	end

	-- Tap chips from the click point (TapFeedback): a few pieces per tap from a small pool
	local tapChips = Effects.TapChips
	check(tapChips ~= nil and tapChips.Chips + tapChips.Crystals + tapChips.Sparks <= 12, "a few pieces per tap")
	check(tapChips ~= nil and tapChips.MaxParts >= tapChips.Chips + tapChips.Crystals + tapChips.Sparks and tapChips.MaxParts <= 64,
		"a small pool of parts, enough for one tap")
	check(tapChips ~= nil and tapChips.Speed[1] < tapChips.Speed[2] and tapChips.Life.Spark < tapChips.Life.Chip, "pieces fly at a range of speeds; sparks die first")
	-- The click burst and "+N" at the cursor (TapFeedback)
	local burst = Effects.ClickBurst
	check(burst ~= nil, "EffectsConfig.ClickBurst exists")
	if burst then
		check(math.abs(burst.BurstSeconds - 0.25) < 0.05, "the burst lasts about 0.25 s")
		check(math.abs(burst.NumberSeconds - 0.7) < 0.1, "the number lasts about 0.7 s")
		check(burst.NumberDistance[1] == 30 and burst.NumberDistance[2] == 70, "the number appears 30-70 px from the click")
		check(burst.MaxNumbers >= 1 and burst.MaxNumbers <= 12, "at most about 12 numbers at once (a reused pool)")
		check(burst.MaxBursts >= 1 and burst.MaxBursts <= 12 and burst.Streaks >= 3, "a small pool of bursts, each with a few streaks")
		check(burst.PopScale > 1 and burst.Wobble > 0, "the number pops past full size and wobbles")
	end

	return passed
end
