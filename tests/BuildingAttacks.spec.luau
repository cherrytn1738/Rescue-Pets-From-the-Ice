-- BuildingAttacks spec: the building attacks' config (AttackConfig) against the buildings, the models, the sounds and
-- the doc ("How each building attacks" in docs/GAME_DESIGN.md), and their pure rules (AttackRules): the rhythm, the
-- caps, the sound levels and fades, the face an attack strikes; every building's weighty motion (AttackMotion: the crane,
-- the turret and the other six's timelines, every timing inside the redo's ranges, the pick's arm, their Swing Lab
-- tunables); and that the client's attack modules compile. Run: python tools/run_specs.py BuildingAttacks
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
	for _, name in { "BuildingConfig", "EffectsConfig", "BuildingModels", "AudioConfig", "AttackConfig", "AttackMotion", "AttackRules" } do
		loadPure(name)
	end
	local BuildingConfig, Effects, Models = modules.BuildingConfig, modules.EffectsConfig, modules.BuildingModels
	local Audio, Config, Rules, Motion = modules.AudioConfig, modules.AttackConfig, modules.AttackRules, modules.AttackMotion
	local DesignDoc = loadstring(sources.DesignDoc)()
	local doc = DesignDoc.new(sources["GAME_DESIGN.md"])
	local R = Config.Rules

	local kinds = {}
	for _, kind in Config.Kinds do
		kinds[kind] = true
	end
	local FLYING = { Peck = true, Drill = true } -- (the station's own pick or bit travels: Fly; the others turn theirs: Rig)
	local RIGGED = { Glow = true, Chisel = true, Arc = true, Beam = true }
	local TAP_DB = Audio.Swing.Impact.Db -- (the player's own tap: every building sits well under it)

	-- Every building has an attack, at every tier: a kind, a rhythm, a look, a sound and a mark.
	local count = 0
	for _, building in BuildingConfig.Buildings do
		local id = building.Id
		local spec = Config.Get(id)
		check(spec ~= nil, `{id} has an attack (AttackConfig.Buildings)`)
		check(kinds[spec.Kind] == true and Config.Timings[spec.Kind] ~= nil, `{id}: its kind {spec.Kind} is known and timed`)
		-- (the turret's splash is its fire's own: AttackConfig.Fire)
		check(spec.Kind == "Stream" or (Config.Impacts[spec.Kind] ~= nil and #Config.Impacts[spec.Kind] > 0), `{id}: its kind has impact bursts`)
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
		check(string.sub(spec.Sound, 1, #("Attack" .. id)) == "Attack" .. id, `{id}: its own sound (Attack{id}...)`)
		if spec.Whoosh then
			local whoosh = Audio.Sfx[spec.Whoosh]
			check(whoosh ~= nil and string.match(whoosh.Id, "^rbxassetid://%d+$") ~= nil and whoosh.Volume == 1, `{id}: its whoosh {spec.Whoosh} is an uploaded cue`)
			-- under the whole hit: the impact and, on a heavy hit, its phone layer (their powers added)
			local hitDb = if spec.Phone then 10 * math.log10(10 ^ (spec.Db / 10) + 10 ^ ((spec.Db + spec.PhoneDb) / 10)) else spec.Db
			check(type(spec.WhooshDb) == "number" and spec.WhooshDb <= hitDb - 3, `{id}: its whoosh under its hit`)
		end
		-- clearly heard, but under your tap: while you tap (ducked) between 1 and 14 dB under the tap's level here (the
		-- files differ by a few dB in loudness, so what is heard, 6-10 dB under, is measured in Play:
		-- tools/studio/attack_sound_probe.luau, BUILDING_ATTACKS_REPORT.md "The sound you couldn't hear")
		for _, tier in { 1, 5 } do
			local under = TAP_DB - Rules.Db(spec, tier, { Ducked = true })
			check(under >= 1 and under <= 14, `{id} tier {tier}: {under} dB under the tap while you tap`)
		end
		check(spec.RepeatDb == nil or spec.RepeatDb < spec.Db, `{id}: later strikes quieter or silent`)
		for tier = 1, 5 do
			local speed = Rules.SoundSpeed(spec, tier)
			if spec.Tuned then
				-- a C (1, or an octave down: 0.5) or a fourth down (0.7492: C major into G, still inside C major)
				check(math.abs(speed - 1) < 1e-6 or math.abs(speed - 0.5) < 1e-6 or math.abs(speed - 2 ^ (-5 / 12)) < 1e-3,
					`{id} tier {tier}: a tuned sound stays in C major`)
				if spec.Thump then
					check(speed < Rules.SoundSpeed({ Tuned = true }, tier), `{id} tier {tier}: a heavy tuned hit plays lower than a light one`)
				end
			else
				check(speed >= 0.75 and speed <= 1.1, `{id} tier {tier}: a playback speed of {speed}`)
				if spec.Thump then
					check(speed < Rules.SoundSpeed({}, tier), `{id} tier {tier}: a heavy hit plays lower`)
				end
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
			if FLYING[spec.Kind] and tier <= 4 then
				local set = spec.Fly and spec.Fly[tier]
				check(set ~= nil and type(set.A) == "table" and #set.A > 0, `{id} tier {tier}: its own part travels to the block (Fly)`)
				for _, list in { set.A, set.B } do
					for _, name in list or {} do
						check(type(name) == "string" and not string.find(name, "^" .. id), `{id} tier {tier}: Fly names without the station prefix ({name})`)
					end
				end
			end
			if RIGGED[spec.Kind] and tier <= 4 then
				-- its own parts turn about a real pivot (Aim: yaw and pitch, Turn: about the pivot's axis) or spin in place
				local rig = spec.Rig and spec.Rig[tier]
				check(rig ~= nil, `{id} tier {tier}: its own parts turn (Rig)`)
				local moving = #(rig.Aim or {}) + #(rig.Turn or {}) + #(rig.Spin or {})
				check(moving > 0, `{id} tier {tier}: something on the station moves`)
				if (rig.Aim and #rig.Aim > 0) or (rig.Turn and #rig.Turn > 0) then
					local pivot = rig.Pivot
					check(pivot ~= nil and ((pivot.Centre ~= nil) or (pivot.Top ~= nil) or (pivot.End ~= nil and pivot.Toward ~= nil)
						or (pivot.Attachment ~= nil)), `{id} tier {tier}: a real pivot`)
				end
				if rig.Turn and #rig.Turn > 0 then
					check(rig.Axis == "X" or rig.Axis == "Y" or rig.Axis == "Z", `{id} tier {tier}: the axis it rocks about`)
				end
				if rig.Spin and #rig.Spin > 0 then
					check(rig.SpinAxis == "X" or rig.SpinAxis == "Y" or rig.SpinAxis == "Z", `{id} tier {tier}: the axis it spins about`)
				end
				for _, key in { "Aim", "Yaw", "Turn", "Spin" } do
					for _, name in rig[key] or {} do
						check(type(name) == "string" and not string.find(name, "^" .. id), `{id} tier {tier}: Rig names without the station prefix ({name})`)
					end
				end
			end
			if spec.Kind == "Stream" and tier <= 4 then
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
	check(R.Sound.ThumpDb <= TAP_DB - 6, "the thump under the tap")
	for id, spec in Config.Buildings do
		if spec.Thump then
			check(R.Sound.ThumpDb < spec.Db, `{id}: the thump under its impact`)
		end
	end
	check(R.Sound.CrescendoDuck.Db <= -6 and R.Sound.CrescendoDuck.Seconds >= 0.5, "every building ducks well under a Crescendo")
	local rolls = R.Sound.RollOff
	-- (a zoomed-out camera was measured 48-58 studs from its block, and the back pads' stations 75-95 from it)
	check(rolls.Impact.Min >= 70 and rolls.Whoosh.Min >= 80, "your impacts at full level on your plot; whooshes reach your block")
	check(rolls.Other.Max <= 60 and rolls.Other.Mode == Enum.RollOffMode.Linear, "other plots' sounds gone by 60 studs")
	check(Rules.Audible(false, false, 59) and not Rules.Audible(false, false, 61) and Rules.Audible(true, false, 100), "audible by distance")
	check(math.abs(Rules.Level(0) - Audio.Swing.Reference) < 1e-6 and Rules.Level(nil) == 0, "levels from the swing's reference")
	-- every hit jolts the block but the turret's (a stream of fire has no weight); the heavy ones (from 0.12 studs) thump
	for id, spec in Config.Buildings do
		check((spec.Jolt > 0) == (spec.Kind ~= "Stream"), `{id}: jolts the block ({spec.Jolt}), the turret alone not`)
		check((spec.Thump == true) == (spec.Jolt >= 0.12), `{id}: the low thump on a heavy hit only (jolt {spec.Jolt})`)
		-- a heavy hit's body is low end a phone barely plays: its phone layer, an uploaded crisp top under the impact
		check((spec.Phone ~= nil) == (spec.Thump == true), `{id}: a phone layer on a heavy hit only`)
		if spec.Phone then
			local layer = Audio.Sfx[spec.Phone]
			check(layer ~= nil and string.match(layer.Id, "^rbxassetid://%d+$") ~= nil, `{id}: its phone layer {spec.Phone} is uploaded`)
			check(type(spec.PhoneDb) == "number" and spec.PhoneDb >= -6 and spec.PhoneDb <= 6, `{id}: its phone layer near its impact's level`)
		end
	end
	check(Config.Buildings.WreckingCrane.Jolt >= Config.Buildings.IceDrill.Jolt and Config.Buildings.IceDrill.Jolt > Config.Buildings.IcePickPost.Jolt,
		"the crane jolts hardest, a pick lightly")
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
	check(R.BurstGrowth >= 1 and R.BurstGrowth <= 1.6, "a burst grows with its attack, capped")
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
		and Rules.Db(crane, 1, { Soft = true }) < crane.Db and Rules.Db(crane, 1, { Ducked = true }) < crane.Db
		and Rules.Db(crane, 1, { Crescendo = true }) < Rules.Db(crane, 1, { Ducked = true }), "other, faded, soft, ducked and under a Crescendo: quieter")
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
	-- a whoosh (a lead-in) never takes the last place: it is kept for an impact; unless its building's last whoosh was
	-- over LeadStarve seconds ago (so no building's whoosh loses every time), and the cap never grows
	local leads = Rules.NewSoundGate()
	local now = 5
	for index = 1, R.Sound.MaxAtOnce do -- each building's whoosh played a moment ago, one at a time
		check(leads:Take(now - 1 - index * (R.Sound.Length + 0.01), "plot1/w" .. index, true, true), "a whoosh alone plays")
	end
	check(R.Sound.LeadStarve > 1 + R.Sound.MaxAtOnce * (R.Sound.Length + 0.01), "(the spec's whooshes count as recent)")
	local whooshes = 0
	for index = 1, R.Sound.MaxAtOnce do
		if leads:Take(now, "plot1/w" .. index, true, true) then
			whooshes += 1
		end
	end
	check(whooshes == R.Sound.MaxAtOnce - 1, `recent whooshes take at most {R.Sound.MaxAtOnce - 1} places`)
	check(R.Sound.LeadStarve >= 1 and R.Sound.LeadStarve <= 6, "a starved whoosh: a few seconds without one")
	check(leads:Take(now, "plot1/starved", true, true), "a building without a whoosh for LeadStarve takes the last place")
	check(not leads:Take(now, "plot1/impact", true), "the cap never grows")
	local again = Rules.NewSoundGate()
	for index = 1, R.Sound.MaxAtOnce - 1 do
		again:Take(now, "plot1/i" .. index, true)
	end
	check(again:Take(now, "plot1/impact", true), "the last place is an impact's")

	-- Every building's whoosh: the start of the move that carries its strike, leading into the impact.
	for id, spec in Config.Buildings do
		local times = Motion.Timeline(spec.Kind, Config.Timings[spec.Kind], spec.Strikes)
		check(spec.Whoosh ~= nil, `{id}: a whoosh`)
		check(type(times.Whoosh) == "number" and times.Whoosh >= 0, `{id}: its timeline says when its whoosh plays`)
		local lead = times.Strikes[1] - (times.Whoosh or 0)
		check(lead > 0.05 and lead <= 0.65, `{id}: its whoosh leads into the impact by {lead} s (0.05-0.65)`)
	end


	-- The weighty pilot (the Wrecking Crane and the Flamethrower Turret): the curves, the timelines, the redo's ranges.
	local function near(a, b, tolerance)
		return math.abs(a - b) <= (tolerance or 1e-6)
	end
	for _, curve in { Motion.In, Motion.Out, Motion.InOut } do
		check(near(curve(0, 2.2), 0) and near(curve(1, 2.2), 1) and near(curve(-1, 2), 0) and near(curve(2, 2), 1), "a curve runs 0 to 1, clamped")
	end
	check(Motion.In(0.5, 2) < 0.5 and Motion.Out(0.5, 2) > 0.5, "In starts slow (a heavy thing accelerating), Out ends slow")
	check(near(Motion.Settle(0, 1.5, 2), 0) and near(Motion.Settle(1, 1.5, 2), 1), "Settle runs 0 to 1")
	local overshoot = 0
	for step = 1, 99 do
		overshoot = math.max(overshoot, Motion.Settle(step / 100, 1.5, 2.2))
	end
	check(overshoot > 1.02, "Settle overshoots before it settles (heavy things overshoot on the way back)")
	check(near(Motion.Wobble(0, 2.5, 2.4), 1) and near(Motion.Wobble(1, 2.5, 2.4), 0), "Wobble runs from the kick back to rest")

	local swing = Config.Timings.Swing
	local T = Motion.CraneTimes(swing)
	check(T.Top < T.Drop and T.Drop < T.Contact and T.Contact < T.Free and T.Free < T.Out and T.Out < T.Rest and T.Rest <= T.End
		and T.SlewOut < T.SlewHome and T.SlewHome <= T.End, "the crane: wind-up, drop, contact, hit-stop, rebound, settle, in order")
	check(swing.Slew <= T.Drop, "the boom faces the strike before the ball drops")
	check(swing.WindUp >= 0.15 and swing.WindUp <= 0.35, "the crane's anticipation lasts 0.15-0.35 s")
	check(swing.Drop >= 0.06 and swing.Drop <= 0.2, "the crane's drop is fast")
	check(swing.HitStop >= 0.04 and swing.HitStop <= 0.08, "the crane's hit-stop lasts 40-80 ms")
	check(swing.Squash > 0 and swing.Squash <= 0.1, "the ball squashes at most 10% at contact")
	check(swing.SlewBack >= 0.2 and swing.SlewBack <= 0.4 and swing.Recoil >= 0.2 and swing.Recoil <= 0.4, "the crane's recoil lasts 0.2-0.4 s")
	check(swing.WindPower > 1 and swing.SlewPower > 1, "the crane's wind-up and turn ease in and out (custom curves, not linear)")
	check(swing.SlewBounces > 0 and swing.Bounce > 0 and swing.SettleSwings > 0, "the boom and the ball overshoot on their way back")
	-- the pendulum: rest, swung back, a breath, the drop fastest as it meets the face, frozen, back off it, settled
	local back, contact = math.rad(30), math.rad(4)
	local function angle(t)
		return Motion.PendulumAngle(swing, t, back, contact)
	end
	check(near(angle(0), 0) and near(angle(T.Top), -back) and near(angle(T.Drop), -back) and near(angle(T.Contact), contact, 1e-5),
		"the pendulum: rest, swung back, held, then meets the face at its contact angle")
	check(near(angle((T.Contact + T.Free) / 2), contact), "the ball holds still against the face through the hit-stop")
	check(near(angle(T.Out), -back * swing.Bounce, 1e-5) and near(angle(T.End), 0), "it bounces back on its cable, then hangs at rest")
	local h = 0.004
	local dropSpeed = (angle(T.Contact) - angle(T.Contact - h)) / h
	local earlySpeed = (angle(T.Drop + swing.Drop * 0.3) - angle(T.Drop + swing.Drop * 0.3 - h)) / h
	check(dropSpeed > earlySpeed * 2 and dropSpeed > 0, "a real pendulum: slow off the top, fastest as it meets the face")
	local leave = (angle(T.Free + h) - angle(T.Free)) / h
	check(leave < 0 and math.abs((angle(T.Out) - angle(T.Out - h)) / h) < math.abs(leave) * 0.1, "the rebound: fastest off the face, still at its far end")
	local overshoot = 0
	for step = 1, 200 do
		local at = T.Out + (T.Rest - T.Out) * step / 200
		overshoot = math.max(overshoot, angle(at))
	end
	check(overshoot > 0, "the ball swings back past hanging straight before it settles (an overshoot)")
	local continuous = true
	for step = 1, 400 do
		local at = T.End * step / 400
		if math.abs(angle(at) - angle(at - T.End / 400)) > math.rad(12) then
			continuous = false
		end
	end
	check(continuous, "the cable's angle never jumps (no frame teleports the ball)")
	check(near(Motion.SlewAngle(swing, 0, 0.2), 0) and near(Motion.SlewAngle(swing, swing.Slew, 0.2), 0.2) and near(Motion.SlewAngle(swing, T.Contact, 0.2), 0.2)
		and near(Motion.SlewAngle(swing, T.End, 0.2), 0), "the boom turns to the strike, holds through the hit, turns back to rest")
	-- the chain: trails as the ball sets off, whips on as it stops against the face, settles, never past ChainMax
	local state, biggest, atHit = {}, 0, 0
	for step = 1, math.ceil(T.End * 240) do
		local at = step / 240
		local bend = Motion.ChainSway(swing, state, at, angle)
		biggest = math.max(biggest, math.abs(bend))
		if at >= T.Contact and at < T.Contact + 0.05 then
			atHit = math.max(atHit, bend)
		end
	end
	check(biggest > 0.01 and biggest <= swing.ChainMax + 1e-9, "the chain sways link by link, never past ChainMax")
	check(atHit > 0, "the chain whips on towards the face as the ball stops against it")
	local again = {}
	local b1 = Motion.ChainSway(swing, again, T.Contact + 0.02, angle)
	local b2 = Motion.ChainSway(swing, again, 0.1, angle)
	local fresh = Motion.ChainSway(swing, {}, 0.1, angle)
	check(near(b2, fresh, 1e-9) and b1 ~= b2, "the chain starts again when its clock is set back (Studio's pinned frames)")
	check(near(Rules.StrikeTimes("Swing", 1)[1], T.Contact) and near(Rules.Duration("Swing", 1), T.End), "the crane's strike lands at contact")

	local stream = Config.Timings.Stream
	local S = Motion.StreamTimes(stream, 3)
	check(S.Fire < S.Contact and S.Contact < S.Strikes[2] and S.Strikes[2] < S.Strikes[3] and S.Strikes[3] <= S.Cut and S.Cut < S.End,
		"the turret: aim, charge, fire, contact, pulses, cut, in order")
	check(near(S.Contact - S.Fire, stream.Travel) and stream.Travel >= 0.1 and stream.Travel <= 0.2, "the fire travels to the block in about 0.15 s")
	for index = 2, 3 do
		check(S.Launches[index] >= S.Fire and near(S.Strikes[index] - S.Launches[index], stream.Travel), `pulse {index} left the nozzle its travel time before it lands`)
	end
	check(stream.Charge >= 0.15 and stream.Charge <= 0.35, "the turret's anticipation lasts 0.15-0.35 s")
	check(stream.Kick >= 0.02 and stream.Kick <= 0.1, "the turret's kick is fast")
	check(stream.HitStop >= 0.04 and stream.HitStop <= 0.08, "the turret's hit-stop lasts 40-80 ms")
	check(stream.Settle >= 0.2 and stream.Settle <= 0.4 and stream.Return >= 0.2 and stream.Return <= 0.4, "the turret's recoil settles over 0.2-0.4 s")
	check(stream.SettleBounces > 0 and stream.AimBounces > 0, "the gun overshoots and settles")
	check(near(Rules.StrikeTimes("Stream", 3)[1], S.Contact) and near(Rules.Duration("Stream", 3), S.End), "the turret's first strike lands at contact")

	-- The other six: each timeline in order, its hit-stop 40-80 ms, its strikes inside it, and the same times as AttackRules.
	local SIX = {
		Peck = { "Top", "Snap", "Contact", "Free", "Home", "End" },
		Glow = { "Aimed", "Pulse", "Contact", "Free", "Fade", "End" },
		Chisel = { "Contact", "Free", "End" },
		Drill = { "Plunge", "Race", "Erupt", "Contact", "Free", "Sink", "Hidden", "End" },
		Arc = { "Top", "Stroke", "Launch", "Contact", "Free", "End" },
		Beam = { "Tilted", "Snap", "Contact", "Free", "Cut", "End" },
	}
	for kind, order in SIX do
		local m = Config.Timings[kind]
		local strikes = 3
		for _, spec in Config.Buildings do
			if spec.Kind == kind then
				strikes = spec.Strikes
			end
		end
		local times = Motion.Timeline(kind, m, strikes)
		for index = 2, #order do
			check(times[order[index - 1]] < times[order[index]], `{kind}: {order[index - 1]} before {order[index]}`)
		end
		check(m.HitStop >= 0.04 and m.HitStop <= 0.08 and near(times.Free - times.Contact, m.HitStop), `{kind}: a hit-stop of 40-80 ms at contact`)
		check(#times.Strikes == strikes and near(times.Strikes[1], times.Contact), `{kind}: {strikes} strikes, the first at contact`)
		for index, at in times.Strikes do
			check(at > 0 and at < times.End and (index == 1 or at > times.Strikes[index - 1]), `{kind}: strike {index} in order, inside the attack`)
		end
		check(near(Rules.Duration(kind, strikes), times.End) and near(Rules.StrikeTimes(kind, strikes)[1], times.Contact), `{kind}: AttackRules' times are its timeline's`)
	end
	check(Config.Timings.Peck.WindUp >= 0.15 and Config.Timings.Peck.WindUp <= 0.35 and Config.Timings.Arc.WindUp >= 0.15 and Config.Timings.Arc.WindUp <= 0.35
		and Config.Timings.Glow.Heat >= 0.15 and Config.Timings.Glow.Heat <= 0.35 and Config.Timings.Beam.Charge >= 0.15 and Config.Timings.Beam.Charge <= 0.35
		and Config.Timings.Chisel.SpinUp >= 0.15 and Config.Timings.Chisel.SpinUp <= 0.35, "each wind-up (swing back, heave, heat, charge, spin-up) lasts 0.15-0.35 s")
	check(Config.Timings.Peck.Snap <= 0.1 and Config.Timings.Drill.Erupt <= 0.1 and Config.Timings.Beam.Snap <= 0.1, "the strikes themselves are fast")
	-- the pick's spring arm: rigid bars (each keeps its length at every stretch), reaching exactly the distance asked
	local bar = Motion.TongsBar(30, 9, 30, Config.Timings.Peck.FoldDegrees)
	local folded = 10 * bar * math.cos(math.rad(Config.Timings.Peck.FoldDegrees))
	check(near(10 * bar * math.cos(math.rad(30)) - folded, 30, 1e-6), "the arm's bars are sized to reach the block, folded to open")
	for _, length in { folded, folded + 10, folded + 30 } do
		local cell, h = Motion.Tongs(length, 9, bar)
		check(near(cell * cell + 4 * h * h, bar * bar, 1e-6) and near(cell * 10, length, 1e-6), `the arm at {length} studs: rigid bars on pins`)
	end
	-- the lava's arc: from the nozzle to the face, its apex in the middle, its velocity along the curve
	local a, b = Vector3.new(0, 2, 0), Vector3.new(20, 4, 0)
	check((Motion.Lob(a, b, 5, 0) - a).Magnitude < 1e-6 and (Motion.Lob(a, b, 5, 1) - b).Magnitude < 1e-6
		and near(Motion.Lob(a, b, 5, 0.5).Y, 3 + 5), "the lob runs from the nozzle to the face, apex in the middle")
	local d = (Motion.Lob(a, b, 5, 0.3 + 1e-4) - Motion.Lob(a, b, 5, 0.3)) / 1e-4
	check((d - Motion.LobVelocity(a, b, 5, 0.3)).Magnitude < 1e-2, "the blob flies along its curve")
	check(near(Motion.Rebound(0, 1, 1.5), 0) and near(Motion.Rebound(1, 1, 1.5), 0) and Motion.Rebound(0.3, 1, 1.5) > 0, "a kick out and back to rest")

	-- the client's attack modules compile (they can't run here: they need the game)
	for _, name in { "BuildingAttacks", "AttackMachines" } do
		local chunk, problem = loadstring(sources[name], name)
		check(chunk ~= nil, `{name} compiles: {problem}`)
	end

	-- the crane's rig and the turret's pivots, tiers 1-4
	local crane, turret = Config.Get("WreckingCrane"), Config.Get("FlamethrowerTurret")
	check(crane.Kind == "Swing" and turret.Kind == "Stream", "the pilot: the crane swings, the turret streams")
	for tier = 1, 5 do
		local rig = crane.Rig and crane.Rig[tier]
		local atts = Models.Buildings.WreckingCrane[tier].Attachments
		check(rig ~= nil and #rig.Slew > 0 and table.find(rig.Slew, "Boom") ~= nil and #rig.Swing > 0 and table.find(rig.Swing, "Ball") ~= nil,
			`crane tier {tier}: the boom turns, the ball swings`)
		check(rig.Back > 0 and rig.Back <= 45 and rig.BoomRadius > 0, `crane tier {tier}: its swing back ({rig.Back} degrees) and its boom's thickness`)
		for _, name in { "Pivot", "Ball", "SlewAxis", "BoomHeel" } do
			check(atts[name] ~= nil, `crane tier {tier}: its {name} attachment`)
		end
		local cable = atts.Pivot.Position - atts.Ball.Position
		check(cable.Y > 2 and Vector3.new(cable.X, 0, cable.Z).Magnitude < 0.05, `crane tier {tier}: the ball hangs straight under the boom's tip ({cable.Y} studs)`)
		local reach = Vector3.new(atts.Pivot.Position.X - atts.SlewAxis.Position.X, 0, atts.Pivot.Position.Z - atts.SlewAxis.Position.Z).Magnitude
		check(reach > 30, `crane tier {tier}: its long boom reaches {reach} studs out from its turn`)
		if tier >= 2 then
			check(rig.Links and rig.Links >= 4 and rig.Chain and #rig.Chain > 0 and rig.Link and #rig.Link > 0 and atts.ChainEnd ~= nil,
				`crane tier {tier}: a chain of {rig.Links} links, swung link by link`)
		end
		local aim = turret.Aim[tier]
		if tier <= 4 then
			local axes = (if aim.Axis.Attachment then 1 else 0) + (if aim.Axis.Part then 1 else 0) + (if aim.Axis.Centre then 1 else 0)
			check(axes == 1 and type(aim.Yaw) == "table", `turret tier {tier}: one pivot, and the parts that only turn`)
			if aim.Axis.Attachment then
				check(Models.Buildings.FlamethrowerTurret[tier].Attachments[aim.Axis.Attachment] ~= nil, `turret tier {tier}: its pivot {aim.Axis.Attachment} exists`)
			end
		end
	end

	-- The turret's cartoon fire (AttackConfig.Fire): real fire at tiers 1-4, bigger and hotter; plasma and dark fire after.
	local Fire = Config.Fire
	local turretTiers = Config.Buildings.FlamethrowerTurret.Tiers
	for tier = 1, 4 do
		check(turretTiers[tier].Palette == "Fire", `turret tier {tier}: real fire`)
		check(Fire.Heat[tier] > 0 and Fire.Heat[tier] <= 1 and Fire.Size[tier] > 0, `turret tier {tier}: its heat and size`)
		if tier > 1 then
			check(Fire.Heat[tier] > Fire.Heat[tier - 1] and Fire.Size[tier] > Fire.Size[tier - 1], `turret tier {tier}: bigger and hotter than tier {tier - 1}`)
		end
	end
	check(turretTiers[5].Palette == "Dark" and Fire.Heat[5] > 0 and Fire.Size[5] > 0, "the Darkfire Turret: dark fire")
	check(Config.Buildings.FlamethrowerTurret.Signature.Palette == "Plasma", "the 5th upgrade: plasma")
	local function bright(colour: Color3): number
		return math.max(colour.R, colour.G, colour.B)
	end
	for name, palette in Fire.Palettes do
		for _, key in { "Rim", "Body", "Core", "Glow", "Ember" } do
			check(typeof(palette[key]) == "Color3", `fire palette {name}: its {key} colour`)
		end
		check(Effects.Textures[palette.Tongues] ~= nil and string.match(Effects.Textures[palette.Tongues], "^rbxassetid://%d+$") ~= nil,
			`fire palette {name}: its flame tongues ({palette.Tongues}) uploaded`)
		-- a bright core inside every colour, the dark fire's too
		check(bright(palette.Core) > 0.95 and math.min(palette.Core.R, palette.Core.G, palette.Core.B) > 0.75, `fire palette {name}: a white-hot core`)
	end
	check(Config.FirePalette("Nope") == Fire.Palettes.Fire and Config.FirePalette(nil) == Fire.Palettes.Fire, "an unknown palette burns as fire")
	-- real fire: white-yellow core, orange body, red rim; nothing grey or brown in it
	local real = Fire.Palettes.Fire
	check(real.Core.R > 0.95 and real.Core.G > 0.9 and real.Core.B > 0.6, "fire: a white-yellow core")
	check(real.Body.R > 0.95 and real.Body.G > 0.4 and real.Body.G < 0.7 and real.Body.B < 0.2, "fire: a bright orange body")
	check(real.Rim.R > 0.75 and real.Rim.G < 0.3 and real.Rim.B < 0.15, "fire: red only at the rim")
	for _, key in { "Rim", "Body", "Core", "Glow", "Ember" } do
		local h, sat, v = real[key]:ToHSV()
		check(sat > 0.15 or v > 0.95, `fire: its {key} is no grey`)
		check(v > 0.8 and (h < 0.17 or h > 0.97), `fire: its {key} is bright red to yellow, never brown`)
	end
	check(Effects.Textures.FlameBand ~= nil, "the stream's flame-licked band is uploaded")
	check(Fire.LifeMin >= 0.2 - 1e-9 and Fire.LifeMax <= 0.4 + 1e-9 and Fire.LifeMin < Fire.LifeMax, "flame tongues live 0.2-0.4 s")
	check(Fire.TongueShrink < 1, "flame tongues shrink as they fly")
	check(Fire.CoreGlow > 0.4 and Fire.HaloGlow > 0.8, "the core and halo glow")
	check(Fire.EmberRate > 0 and Fire.BounceCount > 0, "embers fly off the stream and bounce off the block")
	check(Fire.WispCount > 0 and Fire.WispCount <= 3, "only a small wisp of smoke, after the splash")
	check(Fire.ScorchHot > 0 and Config.Marks.Scorch ~= nil, "the scorch glows before it cools")
	check(Config.Timings.Stream.WidthBlock > Config.Timings.Stream.WidthNozzle, "a tight stream that widens toward the block")

	-- the Swing Lab's group "Building attacks: tuning": every tunable is a real number, inside its range
	check(Config.LabGroup == "Building attacks: tuning", "the Lab's group")
	local paths = {}
	for _, entry in Config.Tunables do
		local value = Config.TuningGet(entry.Path)
		check(value ~= nil and entry.Min < entry.Max and entry.Step > 0 and value >= entry.Min - 1e-9 and value <= entry.Max + 1e-9,
			`tunable {entry.Path}: {value} in {entry.Min}..{entry.Max}`)
		local known = false
		for _, item in Config.LabSubs do
			known = known or item[1] == entry.Sub
		end
		check(known, `tunable {entry.Path}: in one of the Lab's subgroups`)
		check(not paths[entry.Path], `tunable {entry.Path}: listed once`)
		paths[entry.Path] = true
	end
	for path, range in { ["Swing.WindUp"] = { 0.15, 0.35 }, ["Stream.Charge"] = { 0.15, 0.35 }, ["Swing.HitStop"] = { 0.04, 0.08 },
		["Stream.HitStop"] = { 0.04, 0.08 }, ["Swing.SlewBack"] = { 0.2, 0.4 }, ["Swing.Recoil"] = { 0.2, 0.4 }, ["Stream.Settle"] = { 0.2, 0.4 },
		["Swing.Squash"] = { 0, 0.1 } } do
		for _, entry in Config.Tunables do
			if entry.Path == path then
				check(entry.Min >= range[1] - 1e-9 and entry.Max <= range[2] + 1e-9, `the Lab can't push {path} outside {range[1]}-{range[2]}`)
			end
		end
	end
	local before = Config.TuningGet("Swing.HitStop")
	Config.TuningSet({ ["Swing.HitStop"] = 5 })
	check(near(Config.TuningGet("Swing.HitStop"), 0.08), "a tuned number is kept in its range")
	Config.TuningSet({ ["Swing.HitStop"] = before })
	check(near(Config.TuningGet("Swing.HitStop"), before), "and put back")
	-- the fire's: a tier's number and a colour's channel (0-255)
	check(paths["Fire.Heat.3"] and paths["Fire.Palettes.Fire.Body.G"] and paths["Fire.Palettes.Dark.Core.R"], "the fire's tiers and colours are tunable")
	local heat = Config.TuningGet("Fire.Heat.3")
	Config.TuningSet({ ["Fire.Heat.3"] = 0.42 })
	check(near(Fire.Heat[3], 0.42), "a tier's fire number is tuned in AttackConfig.Fire")
	Config.TuningSet({ ["Fire.Heat.3"] = heat })
	local green = Config.TuningGet("Fire.Palettes.Fire.Body.G")
	check(near(green, math.floor(real.Body.G * 255 + 0.5)), "a colour's channel reads 0-255")
	Config.TuningSet({ ["Fire.Palettes.Fire.Body.G"] = 100 })
	check(math.abs(Fire.Palettes.Fire.Body.G * 255 - 100) < 0.6 and Fire.Palettes.Fire.Body.R > 0.95, "and sets only that channel")
	Config.TuningSet({ ["Fire.Palettes.Fire.Body.G"] = green })
	check(math.abs(Fire.Palettes.Fire.Body.G * 255 - green) < 0.6, "and is put back")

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
