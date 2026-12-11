-- SwingRules spec: the swing's pure rules (store-assets/visual-review/swings/SWING_SPEC.md): the weight curve by tier
-- (section 8's table), each family's timing and contact targets (section 3; done-when: contact 60-90 ms at tier 1, at
-- most 145 ms at tier 18), and the click buffer (section 7). Run: python tools/run_specs.py SwingRules
return function(sources)
	local passed = 0
	local function check(condition, message)
		assert(condition, message)
		passed += 1
	end

	local modules = {}
	local function loadPure(name)
		local chunk = assert(loadstring(sources[name], name))
		setfenv(chunk, setmetatable({
			game = { GetService = function() return modules end },
			script = { Parent = modules },
			require = function(module) return module end,
		}, { __index = getfenv(1) }))
		modules[name] = chunk()
		return modules[name]
	end
	loadPure("SwingTuning")
	local SwingConfig = loadPure("SwingConfig")
	local R = loadPure("SwingRules")

	local function near(value, expected, tolerance)
		return math.abs(value - expected) <= tolerance + 1e-9
	end

	-- w: 0 at tier 1, 1 at tier 18; the exclusive tools' look tiers 19 and 20 just past it
	check(R.Weight(1) == 0 and R.Weight(18) == 1, "w is 0 at tier 1 and 1 at tier 18")
	check(near(R.Weight(19), 1.06, 0.005) and near(R.Weight(20), 1.12, 0.005), "the Twinblade at w 1.06, the Scythe at 1.12")
	check(R.Weight(nil) == 0 and R.Weight(0) == 0, "no tier (or below 1): w 0")
	local last = -1
	for tier = 1, 20 do
		check(R.Weight(tier) > last, "w grows with every tier (" .. tier .. ")")
		last = R.Weight(tier)
	end

	-- Section 8's table, at tiers 1, 5, 10, 14 and 18 (factors to 2 places, milliseconds and dB to the nearest)
	local TABLE = {
		--  tier, playback, pick hit-stop ms, nudge, chip count, chip size, impact pitch, whoosh pitch, whoosh length, body dB, smear transparency, smear lifetime
		{ 1, 1.00, 35, 1, 1, 1, 1.00, 1.00, 1.00, nil, 0.80, 0.05 },
		{ 5, 1.13, 41, 1.35, 1.19, 1.09, 0.95, 0.96, 1.07, nil, 0.67, 0.07 },
		{ 10, 1.29, 48, 1.79, 1.42, 1.21, 0.88, 0.90, 1.16, -14, 0.51, 0.09 },
		{ 14, 1.42, 54, 2.15, 1.61, 1.31, 0.83, 0.86, 1.23, -10, 0.38, 0.11 },
		{ 18, 1.55, 60, 2.5, 1.8, 1.4, 0.78, 0.82, 1.30, -6, 0.25, 0.13 },
	}
	for _, row in TABLE do
		local tier = row[1]
		local c = R.Curve(tier)
		local label = "tier " .. tier .. ": "
		check(near(c.Playback, row[2], 0.005), label .. "playback x" .. row[2])
		check(near(R.Timing("Pick", tier).HitStop * 1000, row[3], 0.5), label .. "the pick's hit-stop " .. row[3] .. " ms")
		check(near(c.Nudge, row[4], 0.005), label .. "the nudge x" .. row[4])
		check(near(c.ChipCount, row[5], 0.005) and near(c.ChipSize, row[6], 0.005), label .. "the chips' count and size")
		check(near(c.ImpactPitch, row[7], 0.005), label .. "the impact pitch x" .. row[7])
		check(near(c.WhooshPitch, row[8], 0.005) and near(c.WhooshLength, row[9], 0.005), label .. "the whoosh's pitch and length")
		if row[10] then
			check(c.BodyDb ~= nil and near(c.BodyDb, row[10], 0.5), label .. "the body thump at " .. row[10] .. " dB")
		else
			check(c.BodyDb == nil, label .. "no body thump yet")
		end
		check(near(c.SmearTransparency, row[11], 0.005) and near(c.SmearLifetime, row[12], 0.005), label .. "the smear")
	end
	-- the pick's and hammer's contact (section 8's rows)
	for index, tier in { 1, 5, 10, 14, 18 } do
		local pick = ({ 75, 85, 97, 107, 116 })[index]
		local hammer = ({ 90, 102, 116, 128, 140 })[index]
		check(near(R.Timing("Pick", tier).Contact * 1000, pick, 0.5), `tier {tier}: the pick's contact at {pick} ms`)
		check(near(R.Timing("Hammer", tier).Contact * 1000, hammer, 0.5), `tier {tier}: the hammer's contact at {hammer} ms`)
	end

	-- Every family: contact quickly after the click, heavier (later) with every tier, in order, the cancel window after
	-- the hit-stop and before the end
	for _, name in SwingConfig.FamilyOrder do
		local first, top = R.Timing(name, 1), R.Timing(name, 18)
		check(first.Contact >= 0.06 - 1e-9 and first.Contact <= 0.09 + 1e-9, name .. ": contact 60-90 ms after a tap at tier 1")
		check(top.Contact <= 0.145 + 1e-9, name .. ": contact at most 145 ms at tier 18")
		check(R.Timing(name, 20).Contact <= 0.15, name .. ": the exclusive tools' tiers stay quick")
		check(first.HitStop >= 0.03 - 1e-9 and first.HitStop <= 0.045 + 1e-9, name .. ": a 30-45 ms hit-stop at tier 1")
		check(top.HitStop >= 0.051 - 1e-9 and top.HitStop <= 0.077 + 1e-9, name .. ": a 51-77 ms hit-stop at tier 18")
		local previous = 0
		for tier = 1, 20 do
			local t = R.Timing(name, tier)
			check(t.Contact > previous, name .. ": a later contact at every tier (" .. tier .. ")")
			previous = t.Contact
			check(t.Hang >= 0 and t.Hang < t.WindUp and t.WindUp < t.Contact and t.Contact + t.HitStop <= t.Rebound
				and t.Rebound < t.Length, name .. ": wind-up, contact, hit-stop, rebound, the return, in order (tier " .. tier .. ")")
			check(near(t.CancelAt, t.Contact + t.HitStop + SwingConfig.Rhythm.CancelAfter, 1e-6) and t.CancelAt < t.Length,
				name .. ": the next swing may start just after the hit-stop, before the end (tier " .. tier .. ")")
		end
	end
	-- the hammer hangs 20 ms at the top of its wind-up from tier 1; the others don't
	check(near(SwingConfig.Families.Hammer.Timing.Hang, 0.02, 1e-6), "the hammer hangs 20 ms at the top from tier 1")
	for _, name in { "Pick", "Axe", "Sword", "Spear" } do
		check(SwingConfig.Families[name].Timing.Hang == 0, name .. ": no hang at tier 1")
	end
	check(SwingConfig.Families.Sword.Timing.Contact < SwingConfig.Families.Hammer.Timing.Contact, "the sword is the quickest, the hammer the slowest")

	-- The click buffer: at most two waiting, the oldest first, none older than BufferMaxAge
	local settings = SwingConfig.Rhythm
	check(settings.BufferSize == 2 and settings.BufferMaxAge == 0.35, "a 2-click buffer, 0.35 s at most")
	local buffer = R.Buffer(settings)
	check(buffer:Push(0, "a") and buffer:Push(0.05, "b"), "two clicks wait")
	check(not buffer:Push(0.1, "c") and buffer:Count() == 2, "a third is dropped (no swing, no tap)")
	local at, item = buffer:Take(0.2)
	check(at == 0 and item == "a", "the oldest comes first")
	check(buffer:Push(0.2, "d") and buffer:Count() == 2, "room again once one is taken")
	at, item = buffer:Take(0.39)
	check(at == 0.05 and item == "b", "the next oldest, still fresh at 0.34 s")
	at = buffer:Take(0.5)
	check(at == 0.2 and buffer:Count() == 0, "...then the last")
	check(buffer:Take(0.5) == nil, "an empty buffer gives nothing")
	buffer:Push(1, "old")
	check(buffer:Take(1.36) == nil and buffer:Count() == 0, "a click older than 0.35 s is dropped, not swung")
	buffer:Push(2, "x")
	buffer:Push(2.1, "y")
	check(buffer:Push(2.4, "z") and buffer:Count() == 2, "a full buffer frees up as its oldest goes stale")
	buffer:Clear()
	check(buffer:Count() == 0, "Clear empties it")

	-- The rhythm (section 7): the click rate, fast chops from 5.5 a second, back below 4 for two clicks, the accent
	local fast = settings.Fast
	check(settings.RateSmoothing == 0.35 and fast.EnterRate == 5.5 and fast.LeaveRate == 4 and fast.LeaveAfter == 2, "the spec's rhythm numbers")
	check(fast.Length == 0.1 and fast.WindUp + fast.Strike == 0.055 and fast.HitStop == 0.015 and fast.AccentStop == 0.03, "a chop: 100 ms, contact at 55, 15 ms stop, 30 on the accent")
	local rhythm = R.Rhythm(settings)
	check(rhythm:Click(0) == "Single" and rhythm:Gap() == nil, "the first click: a single swing, no rate yet")
	local now = 0
	for _ = 1, 6 do
		now += 0.4
		check(rhythm:Click(now) == "Single", "2.5 taps a second: single swings")
	end
	check(near(rhythm:Gap(), 0.4, 1e-6), "...the gap averages 0.4 s")
	local mode
	for _ = 1, 12 do
		now += 0.1
		mode = rhythm:Click(now)
	end
	check(mode == "Fast", "10 taps a second: the fast chops")
	local sides, accents = {}, 0
	for i = 1, 6 do
		local side, accent = rhythm:Chop()
		sides[i] = side
		if accent then
			accents += 1
			check(i % 3 == 0, "every third chop is the accent")
		end
	end
	check(sides[1] ~= sides[2] and sides[2] ~= sides[3] and sides[1] == sides[3], "Left and Right in turn")
	check(accents == 2, "two accents in six chops")
	now += 0.3
	check(rhythm:Click(now) == "Fast", "one slower click: still chopping")
	now += 0.3
	check(rhythm:Click(now) == "Fast" or rhythm:Gap() < 1 / fast.LeaveRate, "the average still above 4 a second: still chopping")
	for _ = 1, 4 do
		now += 0.35
		mode = rhythm:Click(now)
	end
	check(mode == "Single", "slower than 4 a second for two clicks: single swings again")
	for _ = 1, 12 do
		now += 0.1
		mode = rhythm:Click(now)
	end
	check(mode == "Fast", "fast again")
	now += 1
	check(rhythm:Click(now) == "Single" and rhythm:Gap() == nil, "a pause: single swings at once, the rate afresh")

	-- Speeds: a swing hurries only from 3 taps a second, at most 1.5x; a chop is slower by tier but always fits
	local pick = SwingConfig.Family("Pick")
	check(R.SwingSpeed(pick.ImpactAt, pick.HitStop, 1, nil, 0, settings) == 1, "no rate: its own speed")
	check(R.SwingSpeed(pick.ImpactAt, pick.HitStop, 1, 0.4, 0, settings) == 1, "2.5 taps a second: its own speed")
	check(R.SwingSpeed(pick.ImpactAt, pick.HitStop, 1, 0.2, 0, settings) == 1, "5 a second: a pick still reaches its window")
	local hurried = R.SwingSpeed(0.116, 0.06, 1, 0.185, 0, settings)
	check(hurried > 1 and hurried <= settings.MaxSpeed, `a heavy pick at 5.4 a second plays quicker ({hurried})`)
	check(R.SwingSpeed(0.116, 0.06, 1, 0.185, 0.03, settings) > hurried, "...quicker still after waiting in the buffer")
	check(R.SwingSpeed(0.2, 0.06, 1, 0.12, 0.05, settings) == settings.MaxSpeed, "never past MaxSpeed")
	check(near(R.ChopSpeed(0, fast.HitStop, nil, 0, settings), 1, 1e-9), "a tier-1 chop at speed 1")
	check(near(R.ChopSpeed(1, fast.HitStop, 0.3, 0, settings), 1 / (1 + fast.TierSlow), 1e-9), "a tier-18 chop with time to spare: slower by tier")
	for _, w in { 0, 0.5, 1, 1.12 } do
		for _, stop in { fast.HitStop, fast.AccentStop } do
			local speed = R.ChopSpeed(w, stop, 0.1, 0, settings)
			check(speed <= fast.MaxSpeed, "a chop never past its MaxSpeed")
			local cycle = (fast.WindUp + fast.Strike) / speed + stop + settings.CancelAfter
			check(cycle <= 0.1 + 1e-6, `at 10 a second a chop reaches its cancel window in time (w {w}, stop {stop}: {cycle})`)
		end
	end

	-- Predicted HP: each counted contact's damage shows at once; the server's answer (TapSeq) takes it over
	local ledger = R.Ledger(SwingConfig.Predict)
	check(ledger:Outstanding(0) == 0, "nothing predicted at first")
	ledger:Add(5)
	ledger:Add(5)
	check(ledger:Outstanding(0.1) == 10, "two contacts: 10 damage still to come")
	ledger:Sent(1, 0.25)
	ledger:Add(5)
	check(ledger:Outstanding(0.3) == 15, "a sent batch still counts until the server answers")
	ledger:Sent(2, 0.5)
	ledger:Sent(3, 0.6)
	check(#ledger.batches == 2, "an empty batch adds nothing")
	ledger:Ack(1)
	check(ledger:Outstanding(0.6) == 5, "TapSeq 1: the first batch is the server's now")
	ledger:Ack(3)
	check(ledger:Outstanding(0.6) == 0, "TapSeq 3: everything up to it is counted (an answer can cover several batches)")
	ledger:Add(7)
	ledger:Sent(4, 1)
	check(ledger:Outstanding(1 + SwingConfig.Predict.MaxAge - 0.01) == 7, "an unanswered batch counts for MaxAge seconds...")
	check(ledger:Outstanding(1 + SwingConfig.Predict.MaxAge + 0.01) == 0, "...then stops (a lost batch never sticks)")
	ledger:Add(0 / 0)
	ledger:Add(-3)
	ledger:Add(math.huge)
	check(ledger:Outstanding(5) == 0, "no NaN, negative or infinite damage")
	ledger:Add(4)
	ledger:Clear()
	check(ledger:Outstanding(5) == 0, "Clear (a new block) forgets it all")

	-- Auto Pick's swings: each expected by its id until the server's AutoSeq says it landed
	local autoLedger = R.Ledger(SwingConfig.Predict)
	autoLedger:Expect(1, 4, 0)
	autoLedger:Expect(2, 4, 0.5)
	autoLedger:Add(5)
	check(autoLedger:Outstanding(0.6) == 13, "two Auto Pick swings and a tap: 13 still to come")
	autoLedger:AckAuto(1)
	check(autoLedger:Outstanding(0.6) == 9, "AutoSeq 1: the first Auto Pick swing is the server's")
	autoLedger:AckAuto(3)
	check(autoLedger:Outstanding(0.6) == 5, "AutoSeq 3 covers every swing up to it")
	autoLedger:Expect(3, 4, 0.7)
	check(autoLedger:Outstanding(0.7) == 5, "a swing whose AutoSeq came first adds nothing")
	autoLedger:Expect(4, 4, 1)
	check(autoLedger:Outstanding(1 + SwingConfig.Predict.MaxAge - 0.01) == 9, "an unanswered Auto Pick swing counts for MaxAge seconds...")
	check(autoLedger:Outstanding(1 + SwingConfig.Predict.MaxAge + 0.01) == 5, "...then stops")
	autoLedger:Expect(5, 0 / 0, 2)
	autoLedger:Expect(6, -1, 2)
	check(autoLedger:Outstanding(2) == 5, "no NaN or negative Auto Pick damage")
	autoLedger:Expect(7, 4, 2)
	autoLedger:Clear()
	check(autoLedger:Outstanding(2) == 0, "Clear forgets the Auto Pick swings too")

	check(R.ShownHp(100, 30, 1) == 70, "the shown HP: the server's minus what's still to come")
	check(R.ShownHp(100, 0, 1) == 100, "...the server's when nothing is")
	check(R.ShownHp(20, 50, 1) == 1, "never below the held sliver: the final blow is the server's (or its own prediction)")
	check(R.ShownHp(0.5, 5, 1) == 0.5, "a block already under the sliver shows the server's HP")

	-- Reach (section 6): strike distances, the window, the dash, and the client never counting a tap the server drops
	local REACH = SwingConfig.Reach
	local GameConfig = loadPure("GameConfig")
	-- (measured from the poses and each tier's tool: tools/swing_design/specs.py reach)
	for tier, row in { [1] = { "Pick", 3.71 }, [2] = { "Hammer", 4.1 }, [3] = { "Axe", 3.96 }, [5] = { "Sword", 4.83 }, [6] = { "Spear", 6.06 },
		[17] = { "Pick", 5.23 }, [18] = { "Sword", 6.37 }, [20] = { "Axe", 6.53 } } do
		check(near(R.StrikeDistance(row[1], tier), row[2], 1e-9), `tier {tier} ({row[1]}): the strike distance measured, {row[2]} studs`)
	end
	for _, family in SwingConfig.FamilyOrder do
		local measured = REACH.Measured[family]
		for tier = 1, 20 do
			if not measured[tier] then
				check(near(R.StrikeDistance(family, tier), REACH.StrikeDistance[family] + (tier - 1) * REACH.PerTier, 1e-9),
					`{family} at tier {tier} (not its tool): its first tier's distance, growing {REACH.PerTier} a tier`)
			end
		end
	end
	check(R.StrikeDistance("NoSuchFamily", 1) == R.StrikeDistance("Pick", 1), "an unknown family: the pick's")
	check(R.StrikeDistance(nil, nil) == R.StrikeDistance("Pick", 1), "no tool: the pick's")
	local longest = 0
	for _, family in SwingConfig.FamilyOrder do
		for tier = 1, 20 do
			longest = math.max(longest, R.StrikeDistance(family, tier))
		end
	end
	check(longest <= 6.8, "the longest strike distance stays under 6.8 studs")
	-- the client counts a contact only where the server surely takes it (room for lag and a dash's end)
	-- (the server also takes a tap from where you stood up to RangeGrace ago, and waits RangeWait for a dash's end)
	check(longest + REACH.Outside + REACH.CountSlack <= GameConfig.Taps.MaxDistance - 1,
		"a contact counts on the client only at least a stud inside the server's range (the server never drops a hit you saw)")
	check(GameConfig.Taps.MaxDistance == 9, "the server takes taps from within 9 studs of the block")

	check(R.FaceDistance(Vector3.new(0, 5, 0), 5, 5) == 0, "inside the footprint: 0")
	check(near(R.FaceDistance(Vector3.new(0, 3, 11), 5, 5), 6, 1e-9), "straight out from a face: the gap")
	check(near(R.FaceDistance(Vector3.new(8, 0, -9), 5, 5), 5, 1e-9), "off a corner: the diagonal (3, 4 -> 5)")

	local strike = 5.6
	check(R.ReachAction(5.6, strike) == "Swing" and R.ReachAction(5.0, strike) == "Swing" and R.ReachAction(5.75, strike) == "Swing",
		"within strike -0.6 / +0.15: the swing starts in place")
	check(R.ReachAction(5.9, strike) == "Dash" and R.ReachAction(24, strike) == "Dash", "further out, up to 24 studs: a dash in")
	check(R.ReachAction(24.5, strike) == "TooFar", "beyond 24 studs: no swing")
	check(R.ReachAction(4.9, strike) == "StepBack", "too close: a step back")
	check(R.Counts(strike + 0.15, strike) and R.Counts(strike + 0.15 + REACH.CountSlack, strike), "a contact from the window's edge counts")
	check(not R.Counts(strike + 0.15 + REACH.CountSlack + 0.01, strike), "...one further out doesn't (the tool didn't reach the ice)")

	-- the dash: 40 studs a second, eased in and out over 0.06 s
	local speed, ease = REACH.DashSpeed, REACH.DashEase
	check(speed == 40 and ease == 0.06, "the dash runs at 40 studs a second, eased over 0.06 s")
	check(near(R.DashSeconds(18.4, speed, ease), 18.4 / 40 + 0.06, 1e-9), "an 18.4-stud dash takes 0.52 s")
	check(R.DashSeconds(0, speed, ease) == 0, "no distance, no dash")
	for _, distance in { 0.5, 2, 2.4, 6, 18.4 } do
		local total = R.DashSeconds(distance, speed, ease)
		check(near(R.DashTravel(total, distance, speed, ease), distance, 1e-9), `a dash of {distance} studs ends exactly there`)
		local sum, steps, fastest, behind = 0, 2000, 0, 0
		for i = 1, steps do
			local t = (i - 0.5) / steps * total
			local v = R.DashSpeed(t, distance, speed, ease)
			sum += v * total / steps
			fastest = math.max(fastest, v)
			behind = math.max(behind, R.DashTravel(t - total / steps, distance, speed, ease) - R.DashTravel(t, distance, speed, ease))
		end
		check(near(sum, distance, distance * 0.002), `...its speed adds up to its length ({distance})`)
		check(fastest <= speed + 1e-9, `...never faster than 40 studs a second ({distance})`)
		check(behind <= 1e-9, `...never moving back ({distance})`)
		check(R.DashSpeed(0, distance, speed, ease) == 0 and R.DashSpeed(total, distance, speed, ease) == 0, `...from and to a standstill ({distance})`)
	end
	-- where it ends: straight in on the face you stand out from, at the strike distance, level with you along it (Vector3s
	-- are 32-bit); only off a corner does the camera choose, between that corner's two faces
	local spot, normal = R.DashTarget(Vector3.new(2, 0, 15), Vector3.new(0.2, 0, 1), 5, 5, strike)
	check(normal == Vector3.new(0, 0, 1) and near(spot.Z, 5 + strike, 1e-4) and spot.X == 2, "in front of the front face: the front face, straight in")
	spot, normal = R.DashTarget(Vector3.new(0, 0, 15), Vector3.new(-1, 0, 0.3), 5, 5, strike)
	check(normal == Vector3.new(0, 0, 1) and near(spot.Z, 5 + strike, 1e-4) and spot.X == 0,
		"in front of the front face with the camera off to the left: still the front face (the camera doesn't pull you round)")
	spot, normal = R.DashTarget(Vector3.new(-14, 0, 1), Vector3.new(0, 0, 1), 5, 5, strike)
	check(normal == Vector3.new(-1, 0, 0) and near(spot.X, -(5 + strike), 1e-4) and spot.Z == 1, "beside the left face: the left face, whatever the camera")
	spot, normal = R.DashTarget(Vector3.new(12, 0, 12), Vector3.new(1, 0, 0.2), 5, 5, strike)
	check(normal == Vector3.new(1, 0, 0) and spot.Z == 3, "off the front-right corner, the camera to the right: the right face (kept off the corner)")
	spot, normal = R.DashTarget(Vector3.new(12, 0, 12), Vector3.new(0.2, 0, 1), 5, 5, strike)
	check(normal == Vector3.new(0, 0, 1) and spot.X == 3, "off the same corner, the camera in front: the front face")
	spot, normal = R.DashTarget(Vector3.new(12, 0, 12), Vector3.new(-1, 0, -0.1), 5, 5, strike)
	check(normal == Vector3.new(0, 0, 1) or normal == Vector3.new(1, 0, 0), "off a corner the camera picks only one of that corner's two faces")
	spot = R.DashTarget(Vector3.new(20, 0, 15), Vector3.new(0, 0, 1), 5, 5, strike)
	check(spot.X == 3, "...kept off the corners (60% of the half width)")

	-- The Rhythm Streak (section 14) -----------------------------------------------------------------------------
	local ST = SwingConfig.Streak
	check(ST.HitsPerStep == 4 and ST.Steps == 8 and ST.BreakGap == 0.75 and ST.BonusPerStep == 0.08 and ST.Crescendo == 3
		and ST.BigEvery == 4 and ST.BaseNote == 0 and ST.Volume == 0 and ST.ServerLag == 0.4, "the streak's numbers (section 14's table)")
	check(R.StreakCycle(ST) == 32, "a cycle of 32 strikes: 4 a note, 8 notes")
	check(R.StreakStep(0, ST) == 0 and R.StreakStep(1, ST) == 1 and R.StreakStep(4, ST) == 1 and R.StreakStep(5, ST) == 2
		and R.StreakStep(29, ST) == 8 and R.StreakStep(32, ST) == 8 and R.StreakStep(33, ST) == 1 and R.StreakStep(64, ST) == 8 and R.StreakStep(65, ST) == 1,
		"a note every 4 strikes, the 8th (high do) from the 29th; the 33rd starts again at do")
	check(R.StreakPosition(32, ST) == 32 and R.StreakPosition(33, ST) == 1 and R.StreakPosition(0, ST) == 0, "the position in the cycle")
	local crescendos = {}
	for strikes = 1, 200 do
		if R.StreakCrescendo(strikes, ST) then
			table.insert(crescendos, strikes .. "=" .. R.StreakCrescendo(strikes, ST))
		end
	end
	check(table.concat(crescendos, " ") == "32=1 64=2 96=3 128=4 160=5 192=6", "the Crescendo: every 32nd strike, counted in a row (" .. table.concat(crescendos, " ") .. ")")
	check(not R.StreakBig(1, ST) and not R.StreakBig(3, ST) and R.StreakBig(4, ST) and R.StreakBig(8, ST) and not R.StreakBig(nil, ST),
		"every 4th Crescendo in a row is the big one")
	local voicings, allChords = {}, true
	for n = 1, 4 do
		local v = R.StreakVoicing(n, ST, false)
		voicings[n] = table.concat(v, ",")
		local classes = {}
		for _, semitones in v do
			classes[semitones % 12] = true
		end
		allChords = allChords and classes[0] and classes[4] and classes[7] and not classes[2] and not classes[5]
	end
	check(voicings[1] ~= voicings[2] and voicings[2] ~= voicings[3] and voicings[3] ~= voicings[4] and voicings[1] == table.concat(R.StreakVoicing(5, ST), ","),
		"each Crescendo a different voicing in turn (" .. table.concat(voicings, " | ") .. ")")
	check(allChords, "...every one do-mi-sol (a C major chord)")
	check(#R.StreakVoicing(4, ST, true) > #R.StreakVoicing(4, ST, false), "the big one's chord is wider")
	check(R.StreakVoicing(1, { Voicings = { { 0, 4, 7, 12 } }, BaseNote = 2 })[1] == 2, "...on the scale's base note")
	check(R.StreakMultiplier(0, ST) == 1 and R.StreakMultiplier(1, ST) == 1 and math.abs(R.StreakMultiplier(8, ST) - 1.56) < 1e-9,
		"the note's multiplier: x1 at do (a lone tap), +8% a note above it, x1.56 at high do")
	check(R.StreakStrikeMultiplier(1, ST) == 1 and math.abs(R.StreakStrikeMultiplier(31, ST) - 1.56) < 1e-9 and R.StreakStrikeMultiplier(32, ST) == 3
		and R.StreakStrikeMultiplier(33, ST) == 1, "a strike's: its note's, x3 on the Crescendo, and the bonus starts again with the cycle")
	check(R.StreakCap(ST) == 3 and math.abs(R.StreakCap({ Crescendo = 1, BonusPerStep = 0.1, Steps = 8 }) - 1.7) < 1e-9, "the cap: the most any strike gets")
	check(not R.StreakShown(4, ST) and R.StreakShown(5, ST), "the meter and the fizzle from the cycle's second note")
	local scale = {}
	for step = 1, 8 do
		scale[step] = R.StreakNote(step, ST)
	end
	check(R.StreakNote(0, ST) == nil and table.concat(scale, ",") == "0,2,4,5,7,9,11,12", "the notes: do re mi fa sol la ti do (semitones), none at step 0")
	local labels, honest = {}, true
	for step = 1, 8 do
		local multiplier = R.StreakMultiplier(step, ST)
		labels[step] = R.StreakLabel(multiplier)
		local shown = tonumber(string.sub(labels[step], 2))
		honest = honest and shown ~= nil and shown <= multiplier + 1e-9 and multiplier - shown < 0.01
	end
	check(table.concat(labels, " ") == "x1 x1.08 x1.16 x1.24 x1.32 x1.4 x1.48 x1.56" and honest and R.StreakLabel(ST.Crescendo) == "x3",
		"the meter's labels: never more than the multiplier, within 0.01 of it (" .. table.concat(labels, " ") .. "; the Crescendo x3)")
	-- the client's count: a cycle, a Crescendo, breaks after BreakGap, a rescue resets
	local client = R.Streak(ST)
	local last
	local seen = {}
	for i = 1, 64 do
		last = client:Strike(i * 0.1)
		if last.Crescendo then
			table.insert(seen, i .. (if last.Big then "B" else ""))
		end
		if i == 31 then
			check(last.Step == 8 and last.Note == 12 and not last.Crescendo and math.abs(last.Multiplier - 1.56) < 1e-9, "the 31st strike: high do, x1.56")
		elseif i == 33 then
			check(last.Step == 1 and last.Note == 0 and last.Multiplier == 1 and not last.StepUp, "the 33rd: back to do, x1")
		end
	end
	check(table.concat(seen, ",") == "32,64" and last.Crescendo == 2 and last.Multiplier == 3, "two cycles: Crescendos at 32 and 64, x3 each")
	check(client:Check(6.4 + 0.7) == nil, "no break inside BreakGap")
	check(client:Check(6.4 + 0.8) == 64 and client:Step() == 0, "after BreakGap: it breaks (the fizzle), back to 0")
	local first = client:Strike(8)
	check(first.Strikes == 1 and first.Broke == nil and first.Step == 1 and first.Note == 0, "the next strike starts a new streak at do")
	for i = 1, 4 do
		last = client:Strike(8 + i * 0.2)
	end
	check(last.Step == 2 and last.StepUp, "the 5th strike steps up to re (the meter shows)")
	local late = client:Strike(8 + 0.8 + 0.9)
	check(late.Broke == 5 and late.Strikes == 1, "a strike after a gap reports the break it ended (5 strikes) and starts afresh")
	client:Reset()
	check(client:Step() == 0 and client:Check(100) == nil, "a rescue resets it (no fizzle)")
	local long, bigs = R.Streak(ST), {}
	for i = 1, 128 do
		local r = long:Strike(i * 0.1)
		if r.Crescendo then
			table.insert(bigs, if r.Big then "big" else "x")
		end
	end
	check(table.concat(bigs, ",") == "x,x,x,big", "four Crescendos in a row: the 4th is the big one")
	-- the server and the client agree: strikes at 5 and 10 a second, sent in 0.25 s batches arriving late and unevenly
	for _, rate in { 5, 10 } do
		local c = R.Streak(ST)
		local server = { Count = 0 }
		local predicted, applied = 0, 0
		local pendingCount, pendingSum = 0, 0
		local nextSend = 0.25
		local tapAt = 0
		local function send(now)
			if pendingCount > 0 then
				local claim = c:Sent().Count
				local arrival = now + 0.08 + (math.floor(now * 37) % 7) * 0.012 -- (latency 80-150 ms)
				applied += R.ServerStreak(server, arrival, pendingCount, claim, ST, 0.25)
				predicted += pendingSum
				pendingCount, pendingSum = 0, 0
			end
		end
		for i = 1, rate * 12 do
			tapAt = i / rate
			if i == rate * 6 then
				tapAt += 1.0 -- (a pause: the streak breaks on both)
			end
			while nextSend <= tapAt do
				send(nextSend)
				nextSend += 0.25
			end
			local strike = c:Strike(tapAt)
			pendingCount += 1
			pendingSum += strike.Multiplier
		end
		send(nextSend)
		check(math.abs(applied - predicted) < 1e-9, `at {rate} a second: the server applies exactly the multipliers the client showed`)
		check(server.Count == c:Sent().Count, `...and ends on the same count`)
	end
	-- The damage numbers: each hit's number is the server's damage for that hit (TapService shares a batch's damage by
	-- each hit's multiplier, ServerStreak's second result), the per-note bonus and the Crescendo's x3 included
	for _, rate in { 4, 10 } do
		local c = R.Streak(ST)
		local server = { Count = 0 }
		local base = 1234.5 -- (one tap's damage: TapDamage x the damage multiplier)
		local shown, pending = {}, {}
		local worst, hits, crescendos, bumped = 0, 0, 0, false
		local function send(now)
			if #pending == 0 then
				return
			end
			local total, perHit = R.ServerStreak(server, now + 0.1, #pending, c:Sent().Count, ST, 0.25)
			check(#perHit == #pending, `at {rate} a second: one multiplier per hit taken`)
			local damage = #pending * base * math.min(total / #pending, R.StreakCap(ST)) -- (IceBlockService.Damage's iceExtra)
			for i, m in perHit do
				local serverHit = damage * m / total
				worst = math.max(worst, math.abs(serverHit - pending[i]) / serverHit)
				hits += 1
			end
			pending = {}
		end
		local nextSend = 0.25
		for i = 1, rate * 10 do
			local at = i / rate
			while nextSend <= at do
				send(nextSend)
				nextSend += 0.25
			end
			local strike = c:Strike(at)
			local number = R.HitDamage(base, strike.Multiplier, ST)
			table.insert(pending, number)
			if strike.Crescendo then
				crescendos += 1
				check(near(number, base * ST.Crescendo, 1e-6), "the Crescendo's number is x3 the tap")
			elseif strike.Step > 1 then
				bumped = bumped or number > base
			end
		end
		send(nextSend)
		check(worst < 1e-12, `at {rate} a second: every number shown equals the server's damage for that hit ({hits} hits)`)
		check(crescendos >= 1 and bumped, "...through notes above do and a Crescendo")
	end
	check(R.HitDamage(100, nil, ST) == 100 and R.HitDamage(100, 0 / 0, ST) == 100 and R.HitDamage(100, 0.5, ST) == 100,
		"no multiplier (or a bad one): the tap's own damage")
	check(R.HitDamage(100, 99, ST) == 100 * R.StreakCap(ST), "never past the server's cap")
	local seq, decoded = R.DecodeHits(R.EncodeHits(17, { 1 / 3, 2.5e30, 0 }))
	check(seq == 17 and #decoded == 3 and decoded[1] == 1 / 3 and decoded[2] == 2.5e30 and decoded[3] == 0,
		"TapHits round-trips exactly (seq, then each hit's damage)")
	local seq2, decoded2 = R.DecodeHits("5 nan -1 inf 7")
	check(seq2 == 5 and #decoded2 == 1 and decoded2[1] == 7, "...and drops anything that isn't a real damage")
	check(R.DecodeHits(nil) == nil, "...or no answer at all")
	-- the number's look (EffectsConfig.DamageNumbers' shape; the spec's own numbers)
	local settings = {
		Size = 40, Grow = 0.25, Steps = 8, Pop = 1.3, StepPop = 1.6,
		Warmth = { Color3.new(1, 1, 1), Color3.new(1, 0.8, 0.3) },
		Crescendo = { Size = 64, Colour = Color3.new(1, 0.8, 0.2), Pop = 1.7 },
		Finisher = { Size = 76, Colour = Color3.new(1, 0.9, 0.5), Pop = 1.8 },
		Auto = { Size = 28, Colour = Color3.new(0.8, 0.9, 1), Transparency = 0.35 },
	}
	local lastSize, lastWarm = 0, 2
	for step = 1, 8 do
		local look = R.DamageLook({ Step = step }, settings)
		check(look.Size > lastSize and look.Colour.B < lastWarm or step == 1, `note {step}: a little bigger and warmer than the last`)
		lastSize, lastWarm = look.Size, look.Colour.B
	end
	check(R.DamageLook({ Step = 3, StepUp = true }, settings).Pop > R.DamageLook({ Step = 3 }, settings).Pop, "a step up pops more")
	local crescendo = R.DamageLook({ Step = 8, Crescendo = true, Multiplier = ST.Crescendo }, settings)
	check(crescendo.Badge == "x3" and crescendo.Size == 64 and crescendo.Kind == "Crescendo", "the Crescendo: big and gold with \"x3\" beside it")
	local finisher = R.DamageLook({ Step = 2, Final = true }, settings)
	check(finisher.Size >= crescendo.Size and finisher.Size >= R.DamageLook({ Step = 8 }, settings).Size and finisher.Kind == "Finisher",
		"the finisher's is the biggest")
	local auto = R.DamageLook({ AutoId = 4 }, settings)
	check(auto.Kind == "Auto" and auto.Size < R.DamageLook({}, settings).Size and auto.Transparency > 0, "Auto Pick's: smaller and dimmer")
	check(R.DamageLook({ AutoId = 4, Final = true }, settings).Kind == "Finisher", "...but its final blow is the finisher's")

	-- a dropped batch (the server took fewer taps) and a lag break are corrected through the published count
	local c2 = R.Streak(ST)
	local server2 = { Count = 0 }
	for i = 1, 30 do
		c2:Strike(i * 0.1)
	end
	local sent = c2:Sent()
	R.ServerStreak(server2, 3.1, 24, sent.Count, ST, 0.25) -- (6 of the 30 dropped)
	check(server2.Count == 24, "the server counts only the taps it took")
	check(c2:Correct(server2.Count, sent) == -6 and c2:Sent().Count == 24, "the client moves its count to the server's")
	c2:Strike(3.2)
	local sent2 = c2:Sent()
	R.ServerStreak(server2, 3.1 + 2, 1, sent2.Count, ST, 0.25) -- (the batch reaches the server 2 s later: a lag break)
	check(server2.Count == 1, "a lag break on the server starts it from 0")
	c2:Correct(server2.Count, sent2)
	check(c2:Sent().Count == 1 and c2:Step() == 1 and not R.StreakShown(c2:Strikes(), ST), "...and the meter follows: back to do, hidden")
	local stale = c2:Sent()
	c2:Check(10) -- (the client breaks before that batch is answered)
	c2:Strike(10.1)
	check(c2:Correct(0, stale) == 0 and c2:Sent().Count == 1, "an answer to a batch from before a break doesn't touch the new streak")
	-- the final-blow prediction uses the strike's multiplied damage
	check(R.FinalBlow(110, 0, 100 * 1.25, false) and not R.FinalBlow(110, 0, 100, false), "a x1.25 strike of 100 breaks 110 HP, a plain one doesn't")
	check(R.FinalBlow(50, 40, 10 * 1.0, false) and not R.FinalBlow(50, 30, 10, false), "...counting the damage still on its way")
	check(R.FinalBlow(1e9, 0, 1, true), "a block waiting for your hit always breaks")

	-- The finisher (section 10): its contact at tier 1 is the family's + Later (the pick 110 ms), stretched by the tier;
	-- its hit-stop 110 ms + 50 ms x w; its nudge Nudge times the swing's at that tier
	local pickFinish = R.FinisherTiming("Pick", 1)
	check(near(pickFinish.Contact * 1000, 110, 0.5) and near(pickFinish.HitStop * 1000, 110, 0.5), "the pick's finisher: contact at 110 ms, a 110 ms hit-stop at tier 1")
	local heavyFinish = R.FinisherTiming("Pick", 18)
	check(near(heavyFinish.HitStop * 1000, 160, 0.5), "...a 160 ms hit-stop at tier 18")
	check(near(heavyFinish.Contact, pickFinish.Contact * R.Curve(18).Playback, 1e-6), "...slower by the tier, like every swing")
	check(near(heavyFinish.Nudge, R.Curve(18).Nudge * SwingConfig.Finisher.Nudge, 1e-6), "...its nudge x2.5 the tier's")
	for _, name in SwingConfig.FamilyOrder do
		check(R.FinisherTiming(name, 1).Contact > R.Timing(name, 1).Contact, name .. ": the finisher lands later than a swing")
	end
	-- whether the next swing is the finisher: a predicted final blow with room for the creature
	check(R.FinisherNext(100, 0, 100, false, true), "a strike that takes the last HP: the finisher")
	check(R.FinisherNext(100, 60, 40, false, true), "...counting the hits the server hasn't yet")
	check(not R.FinisherNext(100, 50, 40, false, true), "a strike that leaves some HP: a normal swing")
	check(R.FinisherNext(5, 0, 1, true, true), "a block waiting for your hit: the finisher")
	check(not R.FinisherNext(100, 0, 200, true, false), "a full inventory (no room): never the finisher")

	return passed
end
