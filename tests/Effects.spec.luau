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
			check(#set.Lights <= Effects.Rules.MaxLightsPerBuilding, `{building.Id} tier {tier}: at most one real light`)
			check(set.Aura ~= nil and set.Aura.Ring ~= nil and station.Attachments[set.Aura.Spec.Attachment] ~= nil,
				`{building.Id} tier {tier}: an aura ring round its {Effects.Aura.Attachment} point, which the model has`)
			check(set.Aura.Color == Effects.Accents[building.Id].Main, `{building.Id} tier {tier}: its aura in its accent`)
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
			check(#set.Beams == 0 and set.Aura.Ring ~= nil and set.Aura.Color == accent.Main and set.Lights[1].Color == accent.Main,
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

	-- The aura grows with each tier (the doc's table), in the building's colour.
	local function names(set)
		local out = {}
		for _, group in { set.Ambient, set.Hit } do
			for _, emitter in group do
				out[emitter.Name] = true
			end
		end
		return out
	end
	local scrappy = Effects.For("IceDrill", 1)
	check(#scrappy.Ambient == 0 and names(scrappy).Sparks and scrappy.Aura.Ring and not scrappy.Aura.Seams,
		"Scrappy: a faint ring on the ground and sparks on every hit")
	local workshop = Effects.For("IceDrill", 2)
	check(names(workshop).Embers and workshop.Aura.Seams and not workshop.Aura.Lines and workshop.Aura.Ring.Transparency < scrappy.Aura.Ring.Transparency,
		"Workshop: glowing seams, drifting embers, a brighter ring")
	local frost = Effects.For("IceDrill", 3)
	check(names(frost).Rising and names(frost).OrbitMotes and frost.Aura.Lines and frost.Lights[1].Pulse and not frost.Aura.Shell,
		"Frost-tech: an energy field: rising particles, pulsing glow lines, orbiting motes")
	local enchanted = Effects.For("IceDrill", 4)
	check(names(enchanted).Runes and names(enchanted).DarkWisps and enchanted.Aura.Shell and enchanted.Lights[1].Pulse < frost.Lights[1].Pulse,
		"Enchanted: orbiting runes, a glowing aura shell, light pulses and the first wisps of dark energy")
	-- the tier-1 ring reads on snow by day: a thin ring on a wider, darker band in the building's deep colour, every colour
	for id, accent in Effects.Accents do
		local ring = Effects.For(id, 1).Aura.Ring
		local edge = ring.Edge
		local function luma(c: Color3) return 0.3 * c.R + 0.59 * c.G + 0.11 * c.B end
		check(ring.Transparency <= 0.5 and edge ~= nil and edge.Width > ring.Width and edge.Transparency < ring.Transparency
			and luma(edge.Color) < luma(accent.Main) * 0.7, `{id}: the tier-1 ring on a dark band in its colour`)
	end
	check(Effects.For("IceDrill", 2).Aura.Ring.Edge == nil, "Only the tier-1 ring has the dark band")
	for tier = 2, 4 do
		local here, below = Effects.For("IceDrill", tier), Effects.For("IceDrill", tier - 1)
		check(here.Aura.Ring.Transparency < below.Aura.Ring.Transparency and here.Aura.Ring.Width > below.Aura.Ring.Width
			and Effects.LiveParticles(here) > Effects.LiveParticles(below), `tier {tier}: a stronger aura than tier {tier - 1}`)
	end
	check(Effects.Aura.Pulse.From == 3 and Effects.Aura.HitPulse.Depth > 0 and Effects.Aura.HitPulse.Seconds < 1, "the aura breathes from tier 3 and flares on every hit")
	-- (the particles in the building's colour, but for the dust, the steam, the ice chips and the dark wisps)
	local plain = { Dust = true, Steam = true, IceChips = true, DarkWisps = true }
	for id, accent in Effects.Accents do
		for tier = 1, 4 do
			local set = Effects.For(id, tier)
			for _, group in { set.Ambient, set.Hit } do
				for _, emitter in group do
					if not plain[emitter.Name] then
						check((emitter.Color[1] == accent.Main or emitter.Color[1] == accent.Light) and (emitter.Color[2] == accent.Main or emitter.Color[2] == accent.Light),
							`{id} tier {tier}: {emitter.Name} in its accent`)
					end
				end
				for _, emitter in group do
					if emitter.LiftShares then
						check(#emitter.LiftShares == 6 and emitter.Orbit and emitter.RPad, `{emitter.Name}: a height for each of the 6 orbit points`)
					end
				end
			end
		end
	end
	-- each upgrade a step stronger, a Masterwork a last step on top
	for tier = 1, 4 do
		local plainSet, upgraded = Effects.For("SunMirrorTower", tier, false, 0), Effects.For("SunMirrorTower", tier, false, tier)
		check(upgraded.Aura.Ring.Transparency < plainSet.Aura.Ring.Transparency and upgraded.Aura.Ring.Width > plainSet.Aura.Ring.Width
			and Effects.LiveParticles(upgraded) >= Effects.LiveParticles(plainSet), `tier {tier}: its upgrades make the aura stronger`)
	end
	local upgraded4, upgraded5 = Effects.For("SunMirrorTower", 5, false, 4), Effects.For("SunMirrorTower", 5, true, 5)
	check(upgraded5.Aura.Ring.Width > upgraded4.Aura.Ring.Width and upgraded5.Aura.Ring.Transparency <= upgraded4.Aura.Ring.Transparency,
		"a Masterwork's aura: a last burst of intensity")
	local master = Effects.For("IceDrill", 5, true)
	local hasGold = false
	for _, emitter in master.Ambient do
		hasGold = hasGold or emitter.Name == "GoldAura"
	end
	check(hasGold, "a Masterwork adds a golden sparkle aura")

	-- Performance rules (the doc's numbers).
	check(string.find(text, "half rate within 70 studs", 1, true) and Effects.Rules.OtherPlotDistance == 70 and Effects.Rules.OtherPlotRate == 0.5,
		"other plots: particles at half rate within 70 studs, only the glow beyond")
	local upgradesNear = tonumber(string.match(text, "show their upgrade parts only within (%d+) studs of you"))
	check(upgradesNear ~= nil and Effects.Rules.UpgradesDistance == upgradesNear, "other players' upgrade parts: within the doc's distance (" .. tostring(upgradesNear) .. ")")
	check(string.find(text, "At most one real light per building", 1, true) and Effects.Rules.MaxLightsPerBuilding == 1, "at most one real light per building")
	check(Rules.AmbientScale(true, 500, false) == 1, "your own plot: everything")
	check(Rules.AmbientScale(false, 69, false) == 0.5 and Rules.AmbientScale(false, 71, false) == 0, "another plot: half within 70 studs, none beyond")
	check(Rules.AmbientScale(true, 0, true) == 0.5, "reduced effects halve the ice blocks' aura particles")
	-- a faded station keeps its ring and glow at about half strength, still and without its shell
	local faded = Effects.Aura.Faded
	check(faded.Strength >= 0.4 and faded.Strength <= 0.6 and faded.Shell == false
		and string.find(text, "A faded station keeps its ring and glow at about half strength", 1, true) ~= nil, "A faded station's glow: about half, no shell (doc)")
	check(math.abs(Rules.FadedTransparency(0) - (1 - faded.Strength)) < 1e-9 and math.abs(Rules.FadedTransparency(0.4) - (1 - 0.6 * faded.Strength)) < 1e-9
		and Rules.FadedTransparency(1) == 1, "FadedTransparency: the glow's opacity times the faded strength")
	check(Rules.BuildingScale(true, 0, true) == 0 and Rules.BuildingScale(true, 0, false) == 1 and Rules.BuildingScale(false, 71, false) == 0
		and string.find(text, "Reduced effects keeps only the ring and the glow", 1, true) ~= nil,
		"a building's particles: none with reduced effects (its ring and glow stay) or beyond 70 studs on another plot (doc)")
	-- the particle budget per plot: a maxed plot of Masterwork dark towers, or of tier-4 buildings with every upgrade, fits
	local budget = Effects.Rules.PlotParticleBudget
	check(Rules.BudgetScale(budget) == 1 and math.abs(Rules.BudgetScale(budget * 2) - 0.5) < 1e-6, "a plot over its particle budget runs its rates down together")
	for _, case in { { 5, true, 5 }, { 4, false, 4 }, { 3, false, 3 } } do
		local total = 0
		for _, building in BuildingConfig.Buildings do
			total += Effects.LiveParticles(Effects.For(building.Id, case[1], case[2], case[3]))
		end
		check(total <= budget, `a plot of eight tier-{case[1]} buildings (upgrades {case[3]}) keeps {math.floor(total)} particles alive, within {budget}`)
	end
	check(string.find(text, "particle budget", 1, true) ~= nil, "the doc names the particle budget")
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
	-- The click burst at the hit (TapFeedback)
	local burst = Effects.ClickBurst
	check(burst ~= nil, "EffectsConfig.ClickBurst exists")
	if burst then
		check(math.abs(burst.BurstSeconds - 0.25) < 0.05, "the burst lasts about 0.25 s")
		check(burst.MaxBursts >= 1 and burst.MaxBursts <= 12 and burst.Streaks >= 3, "a small pool of bursts, each with a few streaks")
		check(burst.NumberSeconds == nil and burst.MaxNumbers == nil, "the number's settings live in DamageNumbers, not here")
	end
	-- The hit's damage number (TapFeedback; the look: SwingRules.DamageLook)
	local numbers = Effects.DamageNumbers
	check(numbers ~= nil, "EffectsConfig.DamageNumbers exists")
	if numbers then
		check(math.abs(numbers.Seconds - 0.7) < 0.1, "a number lasts about 0.7 s, floating up and fading")
		check(numbers.MaxShown >= 2 and numbers.MaxShown <= 5, "only a few numbers on screen at once (10 taps a second stays readable)")
		check(numbers.FadeSeconds > 0 and numbers.FadeSeconds <= 0.2, "a number pushed out fades quickly")
		check(numbers.MinPx >= 13, "never drawn under 13 px")
		local floor = 0.48 -- (UIKit.HudPx's floor: 844x390 and 667x375 phones)
		for _, size in { numbers.Size, numbers.Auto.Size, numbers.Crescendo.Size, numbers.Finisher.Size } do
			check(math.floor(size * floor + 0.5) >= 13, `{size} px at 1080p is still 13 px or more on a phone`)
		end
		check(numbers.Finisher.Size > numbers.Crescendo.Size and numbers.Crescendo.Size > numbers.Size * (1 + numbers.Grow),
			"the finisher's number is the biggest, then the Crescendo's, then the top of the streak")
		check(numbers.Auto.Size < numbers.Size and numbers.Auto.Transparency > 0, "Auto Pick's numbers are smaller and dimmer")
		check(numbers.Steps == 8, "the number warms over the streak's 8 notes (SwingConfig.Streak.Steps)")
		check(numbers.Pop > 1 and numbers.StepPop > numbers.Pop and numbers.Wobble > 0, "it pops, more on a step up, and wobbles")
		check(numbers.Rise > 0 and numbers.HudGap >= 0, "it floats up, never over the HUD's top band")
	end

	return passed
end
