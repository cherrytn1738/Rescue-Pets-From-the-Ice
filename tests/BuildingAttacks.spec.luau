-- BuildingAttacks spec: the building attacks' config (AttackConfig) against the buildings, the models, the sounds and
-- the doc ("How each building attacks" in docs/GAME_DESIGN.md), and their pure rules (AttackRules): the rhythm, the
-- caps, the sound levels and fades, the face an attack strikes. Run: python tools/run_specs.py BuildingAttacks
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
	for _, name in { "BuildingConfig", "EffectsConfig", "BuildingModels", "AudioConfig", "AttackConfig", "AttackRules" } do
		loadPure(name)
	end
	local BuildingConfig, Effects, Models = modules.BuildingConfig, modules.EffectsConfig, modules.BuildingModels
	local Audio, Config, Rules = modules.AudioConfig, modules.AttackConfig, modules.AttackRules
	local DesignDoc = loadstring(sources.DesignDoc)()
	local doc = DesignDoc.new(sources["GAME_DESIGN.md"])
	local R = Config.Rules

	local kinds = {}
	for _, kind in Config.Kinds do
		kinds[kind] = true
	end
	local MOVING = { Peck = true, Chisel = true, Drill = true, Swing = true } -- (pieces fly to the block)
	local TAP_DB = Audio.Swing.Impact.Db -- (the player's own tap: every building sits well under it)

	-- Every building has an attack, at every tier: a kind, a rhythm, a look, a sound and a mark.
	local count = 0
	for _, building in BuildingConfig.Buildings do
		local id = building.Id
		local spec = Config.Get(id)
		check(spec ~= nil, `{id} has an attack (AttackConfig.Buildings)`)
		check(kinds[spec.Kind] == true and Config.Timings[spec.Kind] ~= nil, `{id}: its kind {spec.Kind} is known and timed`)
		check(Config.Impacts[spec.Kind] ~= nil and #Config.Impacts[spec.Kind] > 0, `{id}: its kind has impact bursts`)
		check(type(spec.Interval) == "table" and spec.Interval[1] > spec.Interval[2] and spec.Interval[2] > 0,
			`{id}: attacks faster with more copies ({spec.Interval[1]} s -> {spec.Interval[2]} s)`)
		check(spec.Strikes >= 1 and spec.Strikes <= 3, `{id}: 1-3 strikes an attack`)
		check(spec.Height > 0 and spec.Height < 1, `{id}: strikes up its face`)
		check(spec.Faces == "Sides" or spec.Faces == "SidesTop", `{id}: Faces is Sides or SidesTop`)
		check(Config.Marks[spec.Mark] ~= nil, `{id}: its mark {spec.Mark} exists`)
		check(spec.Jolt >= 0 and spec.Jolt <= 0.4, `{id}: a jolt of at most 0.4 studs`)
		-- the attack's animation fits inside its fastest rhythm, even early by the jitter
		local fastest = Rules.Duration(spec.Kind, spec.Strikes) / R.MaxSpeed
		check(fastest < spec.Interval[2] * (1 - R.Jitter), `{id}: an attack ({fastest} s at full speed) ends before the next`)
		local times = Rules.StrikeTimes(spec.Kind, spec.Strikes)
		check(#times == spec.Strikes, `{id}: one time per strike`)
		for index, at in times do
			check(at > 0 and at < Rules.Duration(spec.Kind, spec.Strikes), `{id}: strike {index} lands inside the attack`)
		end

		-- the sound: its own cue, uploaded, well under the tap; tuned ones only ever played in C major
		local cue = Audio.Sfx[spec.Sound]
		check(cue ~= nil and type(cue.Id) == "string" and string.match(cue.Id, "^rbxassetid://%d+$") ~= nil,
			`{id}: its sound {spec.Sound} is an uploaded cue`)
		check(cue.Volume == 1 and (cue.Cooldown or 0) == 0, `{id}: its cue leaves the level and the cap to AttackRules`)
		check(spec.Sound == "Attack" .. id, `{id}: its own sound (Attack{id})`)
		check(spec.Db <= TAP_DB - 12, `{id}: {spec.Db} dB, at least 12 dB under the tap ({TAP_DB} dB)`)
		check(spec.RepeatDb == nil or spec.RepeatDb < spec.Db, `{id}: later strikes quieter or silent`)
		check(Rules.Db(spec, 5) <= TAP_DB - 10, `{id}: its dark tower still at least 10 dB under the tap`)
		for tier = 1, 5 do
			local speed = Rules.SoundSpeed(spec, tier)
			if spec.Tuned then
				-- 1 (C stays C) or a fourth down (0.7492: C major into G, still inside C major)
				check(math.abs(speed - 1) < 1e-6 or math.abs(speed - 2 ^ (-5 / 12)) < 1e-3, `{id} tier {tier}: a tuned sound stays in C major`)
			else
				check(speed >= 0.8 and speed <= 1.1, `{id} tier {tier}: a playback speed of {speed}`)
			end
		end

		-- every tier: a look, and something to move (the station's own parts or the built actor)
		for tier = 1, 5 do
			local look = Config.Look(id, tier)
			check(look ~= nil and typeof(look.Colour) == "Color3" and typeof(look.Light) == "Color3", `{id} tier {tier}: an attack colour and a hot core`)
			check(Models.Buildings[id][tier].Attachments.Work ~= nil, `{id} tier {tier}: the station has its Work point (where attacks leave from)`)
			if spec.Kind == "Arc" then
				check(Models.Buildings[id][tier].Attachments.Hit ~= nil, `{id} tier {tier}: the lava leaves the ground at its Hit point`)
			end
			if MOVING[spec.Kind] and tier <= 4 then
				local set = spec.Fly and spec.Fly[tier]
				check(set ~= nil and type(set.A) == "table" and #set.A > 0, `{id} tier {tier}: its own parts fly to the block (Fly)`)
				for _, list in { set.A, set.B } do
					for _, name in list or {} do
						check(type(name) == "string" and not string.find(name, "^" .. id), `{id} tier {tier}: Fly names without the station prefix ({name})`)
					end
				end
			end
			if spec.Aim and tier <= 4 then
				check(spec.Aim[tier] ~= nil and #spec.Aim[tier].A > 0, `{id} tier {tier}: its aiming part (Aim)`)
			end
			if tier == 5 then
				check(look.Colour == Effects.Accents[id].Main, `{id}'s dark tower attacks in its accent`)
				check(look.Line == nil or look.Line.Colour == Effects.Accents[id].Main, `{id}'s dark tower's chain or rope in its accent`)
			end
		end
		check(Config.TierScale[5] > Config.TierScale[4] * 1.4, `{id}: the dark tower attacks at tower scale`)
		if spec.Signature then
			local signed = Config.Look(id, 4, 5)
			for key, value in spec.Signature do
				check(signed[key] == value, `{id}: the 5th upgrade's signature {key} at tiers 1-4`)
			end
			check(Config.Look(id, 5, 5) == spec.Tiers[5], `{id}: the dark tower keeps its own look`)
		end
		count += 1
	end
	check(count == #BuildingConfig.Buildings and count == 8, "all eight buildings attack")
	check(Audio.Sfx[R.Sound.Thump] ~= nil and string.match(Audio.Sfx[R.Sound.Thump].Id, "^rbxassetid://%d+$") ~= nil, "the heavy hits' thump is uploaded")
	check(R.Sound.ThumpDb <= TAP_DB - 12, "the thump well under the tap")
	local heavy = 0
	for _, spec in Config.Buildings do
		if spec.Jolt > 0 then
			heavy += 1
			check(spec.Thump == true, `{spec.Kind}: a heavy hit (it jolts the block) has the low thump`)
		end
	end
	check(heavy == 3 and Config.Buildings.WreckingCrane.Jolt > 0 and Config.Buildings.LavaPump.Jolt > 0
		and Config.Buildings.SunMirrorTower.Jolt > 0, "the crane, the lava and the beam jolt the block; nothing else")
	check(Config.Buildings.IcePickPost.Interval[1] < Config.Buildings.WreckingCrane.Interval[1]
		and Config.Buildings.IcePickPost.Interval[2] < Config.Buildings.WreckingCrane.Interval[2], "picks fast, the crane slow")

	-- The particles: shared textures only, every burst defined.
	for name, particle in Config.Particles do
		check(Effects.Textures[particle.Texture] ~= nil, `particle {name}: texture {particle.Texture} is uploaded`)
		check(particle.Fallback == nil or Effects.Textures[particle.Fallback] ~= nil, `particle {name}: its fallback is uploaded`)
	end
	for kind, list in Config.Impacts do
		if type(list) == "table" and kinds[kind] then
			for _, name in list do
				check(Config.Particles[name] ~= nil and Config.Particles[name].Count ~= nil, `{kind}'s impact {name} is a burst`)
			end
		end
	end

	-- The caps: sounds, marks, impacts, distances.
	check(R.Sound.MaxAtOnce >= 1 and R.Sound.MaxAtOnce <= 4, "at most 4 building sounds at once on your plot")
	check(R.Sound.OtherMaxAtOnce >= 1 and R.Sound.OtherMaxAtOnce <= R.Sound.MaxAtOnce, "fewer from other plots")
	check(R.Sound.FadeTo == 60 and R.Sound.FadeFrom < R.Sound.FadeTo, "other plots' attacks fade out by 60 studs")
	check(R.Sound.OtherDb < 0 and R.Sound.DuckDb < 0, "other plots quieter; ducked under your own tap")
	check(R.OtherDistance == 70, "other plots' attacks: none beyond 70 studs")
	check(R.Marks.Own >= 1 and R.Marks.Own <= 10 and R.Marks.Reduced <= R.Marks.Own and R.Marks.Other == 0, "marks capped: a few on your block, none elsewhere")
	check(R.ImpactsPerSecond > 0 and R.ImpactsPerSecond <= 20, "impact bursts capped a second")
	check(R.MaxSpeed > 1 and R.MaxSpeed <= 2, "the animation speeds up with copies, to a cap")
	check(R.Faded.Scale < 1 and R.Faded.Db < 0 and R.Faded.Interval > 1, "a faded station attacks smaller, quieter, slower")
	check(R.Soft.Scale < 1 and R.Soft.Db < 0 and R.Soft.Interval > 1 and R.Soft.MaxHeight <= 0.5, "soft attacks while the block waits: smaller, quieter, slower, low")
	check(R.Fence.Db < Config.Buildings.IcePickPost.Db and R.Fence.Scale < 1, "the fence pecks lightly")
	for _, mark in Config.Marks do
		check(mark.Life > 0 and mark.Life <= 5 and mark.Size > 0 and mark.Size <= 3, "every mark small and fading")
	end

	-- Rules: the rhythm.
	local pick = Config.Buildings.IcePickPost
	check(math.abs(Rules.Interval(pick, 1) - pick.Interval[1]) < 1e-6, "one copy: the slow end")
	check(math.abs(Rules.Interval(pick, R.SpeedCap) - pick.Interval[2]) < 1e-6, "SpeedCap copies: the fast end")
	check(math.abs(Rules.Interval(pick, 1000) - pick.Interval[2]) < 1e-6, "past the cap: no faster")
	check(Rules.Interval(pick, 10) < Rules.Interval(pick, 1) and Rules.Interval(pick, 50) < Rules.Interval(pick, 10), "more copies, faster")
	check(Rules.Speed(pick, 1) == 1 and Rules.Speed(pick, 100) <= R.MaxSpeed and Rules.Speed(pick, 100) > 1, "animation speed 1 to the cap")

	-- Rules: modes.
	check(Rules.Mode(true, 500, false) == "Full" and Rules.Mode(true, 0, true) == "Reduced", "your plot: full, or reduced")
	check(Rules.Mode(false, 69, false) == "Simple" and Rules.Mode(false, 71, false) == nil, "other plots: simple within 70 studs, none beyond")
	check(Rules.MarkCap("Full") == R.Marks.Own and Rules.MarkCap("Reduced") == R.Marks.Reduced and Rules.MarkCap("Simple") == 0, "mark caps by mode")
	check(Rules.JoltAllowed("Full", false, false, 1) and not Rules.JoltAllowed("Simple", false, false, 1), "jolts on your block only")
	check(not Rules.JoltAllowed("Full", true, false, 1) and not Rules.JoltAllowed("Full", false, true, 1), "no jolt when soft or faded")
	check(not Rules.JoltAllowed("Full", false, false, 0.1), "no jolt right after your own tap")
	check(Rules.Scale(5) == Config.TierScale[5] and Rules.Scale(1, true) < Rules.Scale(1) and Rules.Scale(1, false, true) < Rules.Scale(1), "scale by tier, smaller when faded or soft")

	-- Rules: levels and fades.
	local crane = Config.Buildings.WreckingCrane
	check(Rules.Db(crane, 1) == crane.Db and Rules.Db(crane, 5) > crane.Db, "a higher tier a little fuller")
	check(Rules.Db(crane, 1, { Other = true }) < crane.Db and Rules.Db(crane, 1, { Faded = true }) < crane.Db
		and Rules.Db(crane, 1, { Soft = true }) < crane.Db and Rules.Db(crane, 1, { Ducked = true }) < crane.Db, "other, faded, soft and ducked: quieter")
	check(Rules.Db(crane, 1, { Repeat = true }) == nil, "a strike with no RepeatDb is silent")
	check(Rules.Db(pick, 1, { Fence = true }) == R.Fence.Db, "the fence's level")
	check(Rules.Volume(-20, 0, false) > 0 and Rules.Volume(-20, R.Sound.FadeTo, false) == 0 and Rules.Volume(-20, 100, false) == 0, "other plots fade to nothing by 60 studs")
	check(Rules.Volume(-20, 40, true) > Rules.Volume(-20, 40, false), "your own plot louder than another at the same distance")
	check(Rules.Volume(nil, 0, true) == 0, "no level, no sound")
	check(math.abs(Rules.Volume(0, 0, true) - Audio.Swing.Reference) < 1e-6, "0 dB is the swing's reference volume")

	-- Rules: the sound gate.
	local gate = Rules.NewSoundGate()
	local started = 0
	for index = 1, 10 do
		if gate:Take(0, "plot1/" .. index, true) then
			started += 1
		end
	end
	check(started == R.Sound.MaxAtOnce, `your plot: at most {R.Sound.MaxAtOnce} at once`)
	check(gate:Take(R.Sound.Length + 0.01, "plot1/x", true), "a new one once the others end")
	check(not gate:Take(R.Sound.Length + 0.02, "plot1/x", true), "never the same building within MinGap")
	local other = 0
	for index = 1, 5 do
		if gate:Take(1, "plot2/" .. index, false) then
			other += 1
		end
	end
	check(other == R.Sound.OtherMaxAtOnce, "other plots: their own, smaller cap")

	-- Rules: the face an attack strikes.
	local block = CFrame.new(0, 10, 0)
	local size = Vector3.new(12, 16, 12)
	local camera = Vector3.new(0, 25, 60) -- (the camera south of the block, above it)
	local point, normal = Rules.PickFace(block, size, Vector3.new(40, 0, 0), camera, "Sides", 0.5, 0)
	check(normal:Dot(Vector3.xAxis) > 0.99 or normal:Dot(Vector3.zAxis) > 0.99, "an attacker to the east strikes a face it can reach that the camera sees")
	check(math.abs(point.Y - 10) < 0.01, "halfway up the face")
	local _, avoided = Rules.PickFace(block, size, Vector3.new(30, 0, 30), camera, "Sides", 0.5, 0, Vector3.new(0, 0, 1))
	check(avoided:Dot(Vector3.zAxis) < 0.5, "never the face where you stand and tap, when another can be reached")
	local _, top, onTop = Rules.PickFace(block, size, Vector3.new(40, 0, 0), Vector3.new(0, 80, 1), "SidesTop", 0.5, 0)
	check(onTop and top:Dot(Vector3.yAxis) > 0.99, "seen from above, a beam or lava arc strikes the top")
	local _, side = Rules.PickFace(block, size, Vector3.new(40, 0, 0), Vector3.new(0, 80, 1), "Sides", 0.5, 0)
	check(side.Y == 0, "a side attacker never strikes the top")
	local low = Rules.PickFace(block, size, Vector3.new(40, 0, 0), camera, "Sides", R.Soft.MaxHeight, 0)
	check(low.Y <= 10 + 0.01, "a soft attack lands no higher than halfway, well under the TAP! prompt")

	-- The doc: "How each building attacks".
	local rows = doc:Table({ "Building", "Its attack", "Every (seconds)", "Hits", "Mark", "Jolts the block" })
	check(#rows == 8, "the doc lists eight attacks")
	for index, row in rows do
		local id = DesignDoc.IdOf(row.Building)
		local spec = Config.Get(id)
		check(spec ~= nil and BuildingConfig.Buildings[index].Id == id, `doc row {index}: {row.Building}, in the buildings' order`)
		local slow, fast = string.match(row["Every (seconds)"], "([%d%.]+)%D+([%d%.]+)")
		check(tonumber(slow) == spec.Interval[1] and tonumber(fast) == spec.Interval[2], `{id}: the doc's rhythm {row["Every (seconds)"]}`)
		check(DesignDoc.Number(row.Hits) == spec.Strikes, `{id}: {row.Hits} hits an attack`)
		check(string.find(string.lower(row.Mark), string.lower(spec.Mark), 1, true) ~= nil, `{id}: the doc's mark ({spec.Mark})`)
		check((row["Jolts the block"] == "Yes") == (spec.Jolt > 0), `{id}: the doc's jolt`)
	end

	return passed
end
