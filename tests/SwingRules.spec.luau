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

	check(R.ShownHp(100, 30, 1) == 70, "the shown HP: the server's minus what's still to come")
	check(R.ShownHp(100, 0, 1) == 100, "...the server's when nothing is")
	check(R.ShownHp(20, 50, 1) == 1, "never below the held sliver: the final blow is the server's (or its own prediction)")
	check(R.ShownHp(0.5, 5, 1) == 0.5, "a block already under the sliver shows the server's HP")

	return passed
end
