-- Juice spec: JuiceRules (the effects while you tap grow with the Rhythm Streak) and SwingConfig.Juice (every number a
-- Swing Lab slider, inside its range).
-- Run: python tools/run_specs.py Juice
return function(sources)
	local passed = 0
	local function check(condition, message)
		assert(condition, message)
		passed += 1
	end

	local beside = { SwingTuning = assert(loadstring(sources.SwingTuning, "SwingTuning"))() }
	local chunk = assert(loadstring(sources.SwingConfig, "SwingConfig"))
	setfenv(chunk, setmetatable({
		script = { Parent = beside },
		require = function(module)
			return module
		end,
	}, { __index = getfenv(1) }))
	local SwingConfig = chunk()
	local JuiceRules = assert(loadstring(sources.JuiceRules, "JuiceRules"))()
	local J = SwingConfig.Juice
	local steps = SwingConfig.Streak.Steps

	-- Heat: nothing before the streak and at its first note, the top note 1, rising in between
	check(JuiceRules.Heat(0, steps) == 0 and JuiceRules.Heat(nil, steps) == 0, "no streak: no heat")
	check(JuiceRules.Heat(1, steps) == 0, "the first note: cold")
	check(JuiceRules.Heat(steps, steps) == 1, "the top note: full heat")
	for step = 2, steps do
		check(JuiceRules.Heat(step, steps) > JuiceRules.Heat(step - 1, steps), `note {step} is hotter than note {step - 1}`)
	end
	check(JuiceRules.Heat(99, steps) == 1, "never past full heat")

	-- Colour: blue at the first note, gold at the top, warmer (more red, less blue) as the notes climb
	local function near(a, b)
		return math.abs(a.R - b.R) + math.abs(a.G - b.G) + math.abs(a.B - b.B) < 1e-4
	end
	check(near(JuiceRules.Colour(0, J), J.Cold) and near(JuiceRules.Colour(1, J), J.Warm), "Cold at 0, Warm at 1")
	check(J.Cold.B > J.Cold.R and J.Warm.R > J.Warm.B, "Cold is blue, Warm is gold")
	local last = JuiceRules.Colour(0, J)
	for step = 2, steps do
		local colour = JuiceRules.Colour(JuiceRules.Heat(step, steps), J)
		check(colour.R >= last.R and colour.B <= last.B, `note {step}: warmer than the note before`)
		last = colour
	end

	-- Scale and Count: bigger and more up the notes; reduced effects drop the extras
	check(JuiceRules.Scale(10, 0, J) == 10, "no heat: the base size")
	check(math.abs(JuiceRules.Scale(10, 1, J) - 10 * (1 + J.Grow)) < 1e-9, "the top note: 1 + Grow times")
	check(JuiceRules.Count(4, 1, J) >= JuiceRules.Count(4, 0, J), "more at the top than at the first note")
	check(JuiceRules.Count(4, 1, J, true) == 0 and JuiceRules.Count(4, 1, J, true, 1) == 1, "reduced effects: none, or the count it keeps")

	-- The ripple: a ring that grows, sparkles that fly
	check(J.Ripple.Size > J.Ripple.Start and J.Ripple.Seconds > 0 and J.Ripple.Max >= 1, "the ripple grows, takes time and is pooled")

	-- Crystals to the counter: never more than Max in the air, the rest merge; the flight starts and ends where it should
	-- and bows upwards on the way
	local C = J.Crystals
	local new, merged = JuiceRules.Merge(0, 3, C.Max)
	check(new == 3 and merged == 0, "room in the air: every shard flies")
	new, merged = JuiceRules.Merge(C.Max - 1, 3, C.Max)
	check(new == 1 and merged == 2, "one place left: one flies, two merge")
	new, merged = JuiceRules.Merge(C.Max + 4, 2, C.Max)
	check(new == 0 and merged == 2, "over the cap: all merge")
	local from, to = Vector2.new(800, 600), Vector2.new(100, 80)
	check((JuiceRules.Arc(from, to, C.Arc, 0) - from).Magnitude < 1e-6 and (JuiceRules.Arc(from, to, C.Arc, 1) - to).Magnitude < 1e-6, "the flight starts at the hit and ends on the counter")
	local middle = JuiceRules.Arc(from, to, 0.3, 0.5)
	check(middle.Y < (from.Y + to.Y) / 2, "the flight bows upwards")
	check(C.Max >= 1 and C.PerHit >= 1 and C.MergeGrow >= 1, "shards a hit, a cap, merged shards grow")

	-- The edge glow: none without a streak, faint at the first note, stronger up the notes, the flare stronger still
	local E = J.EdgeGlow
	check(JuiceRules.EdgeGlow(false, 0, 0, E) == 1, "no streak: no glow")
	check(JuiceRules.EdgeGlow(true, 0, 0, E) == E.Faint and E.Faint < 1, "the first note: faint")
	local previous = 1
	for step = 1, steps do
		local shown = JuiceRules.EdgeGlow(true, JuiceRules.Heat(step, steps), 0, E)
		check(shown <= previous, `note {step}: at least as strong as the note before`)
		previous = shown
	end
	check(JuiceRules.EdgeGlow(true, 1, 1, E) == E.Flare and E.Flare < E.Full, "the Crescendo flares past the top note")
	check(E.Full >= 0.3, "soft even at the top: never a strong full-screen glow")

	-- Speed lines: at the edges only (never halfway to the middle), capped, see-through
	local L = J.SpeedLines
	check(L.Depth > 0 and L.Depth < 0.5, "speed lines stay near the edges")
	check(L.Max >= 1 and L.Max <= 30 and L.Transparency >= 0.3, "speed lines are few and subtle")

	-- The HP bar's white chunk: appears where the HP was, hangs, then drains to the fill; never past MaxLag
	local B = J.Bar
	check(JuiceRules.BarTrail(nil, 0.8, false, 0.016, B) == 0.8, "a new block: no chunk")
	check(JuiceRules.BarTrail(0.5, 0.8, true, 0.016, B) == 0.8, "the HP went up: no chunk")
	check(JuiceRules.BarTrail(0.9, 0.8, true, 0.016, B) == 0.9, "a hit: the chunk hangs where the HP was")
	local trail = 0.9
	for _ = 1, 600 do
		trail = JuiceRules.BarTrail(trail, 0.8, false, 1 / 60, B)
	end
	check(trail == 0.8, "after its hang the chunk drains to the fill")
	local half = JuiceRules.BarTrail(0.9, 0.8, false, B.Drain / 10, B)
	check(half < 0.9 and half > 0.8, "draining takes about Drain seconds, not one frame")
	check(JuiceRules.BarTrail(1, 0.2, true, 0.016, B) == 0.2 + B.MaxLag, "a huge hit: the chunk is at most MaxLag long")

	-- The streak meter: a hop that settles within its time; a few sparkles, more up the notes but never past its pool
	local Meter = J.Meter
	check(Meter.Bounce > 0 and Meter.Seconds > 0 and Meter.TrailSeconds > 0, "the pip hops and the sparkles run")
	check(JuiceRules.Count(Meter.Trail, 1, J) <= 8, "the sparkles at the top note fit the meter's pool of 8")
	check(JuiceRules.Count(Meter.Trail, 0, J, true) == 0, "reduced effects: no sparkles")

	-- The creature in the ice: still at first, subtle early, strongest at the end, always rising
	local Cr = J.Creature
	check(JuiceRules.Struggle(0, Cr) == 0 and JuiceRules.Struggle(Cr.From, Cr) == 0, "a fresh block: the creature is still")
	check(JuiceRules.Struggle(1, Cr) == 1, "the last sliver: the hardest struggle")
	check(JuiceRules.Struggle(0.5, Cr) < 0.5, "subtle at first: halfway, less than half the struggle")
	local before = 0
	for i = 1, 20 do
		local now = JuiceRules.Struggle(i / 20, Cr)
		check(now >= before, `more struggle as the HP goes ({i * 5}% gone)`)
		before = now
	end

	-- Shards towards the camera: none on a light early hit, more with the tier, the note and a heavy hit, capped
	local Sh = J.Shards
	check(JuiceRules.Shards(0, 0, false, Sh) == 0, "tier 1, no streak, a plain hit: no shards")
	check(JuiceRules.Shards(1, 0, false, Sh) > 0, "tier 18: shards")
	check(JuiceRules.Shards(0, 1, false, Sh) > 0, "the top note: shards")
	check(JuiceRules.Shards(0, 0, true, Sh) > 0, "a heavy hit: shards")
	check(JuiceRules.Shards(1, 1, false, Sh) >= JuiceRules.Shards(0.5, 0.5, false, Sh), "more with the tier and the note")
	check(JuiceRules.Shards(1.12, 1, true, Sh) == Sh.Max, "never past Max")
	check(Sh.Near >= 2, "shards fade before they reach the camera")

	-- Phones draw lighter: fewer sprites at once, fewer shards a hit; a PC keeps its own
	check(JuiceRules.SpriteCap(J, false) == J.Sprites, "a PC: the whole sprite pool")
	check(JuiceRules.SpriteCap(J, true) < J.Sprites, "a phone: a smaller sprite pool")
	check(JuiceRules.SpriteCap({ Sprites = 10, Phone = { Sprites = 40 } }, true) == 10, "a phone never more than a PC")
	check(JuiceRules.PhoneShards(Sh.Max, J, false) == Sh.Max, "a PC: every shard")
	check(JuiceRules.PhoneShards(Sh.Max, J, true) < Sh.Max, "a phone: fewer shards")
	check(JuiceRules.PhoneShards(0, J, true) == 0, "none stays none")

	-- The Crescendo burst: a gentle bloom (no strong flash), confetti within the sprites' pool
	local Cb = J.Crescendo
	check(Cb.Bloom <= 1 and Cb.BloomSeconds <= 0.6, "the bloom pulse is quick and gentle")
	check(math.max(Cb.Confetti, Cb.BigConfetti) < J.Sprites, "the confetti fits the sprites' pool")
	check(Cb.RingTransparency >= 0.1, "the shockwave is a see-through ring")

	-- The rainbow: the six colours in turn, blended in between, round again; faster steps at faster tapping
	local R = J.Rainbow
	local colours = R.Colours
	check(#colours == 6, "six colours: red, orange, yellow, green, blue, purple")
	local function near(a: Color3, b: Color3): boolean
		return math.abs(a.R - b.R) < 1e-3 and math.abs(a.G - b.G) < 1e-3 and math.abs(a.B - b.B) < 1e-3
	end
	for i = 1, #colours do
		check(near(JuiceRules.Rainbow(i - 1, colours), colours[i]), `colour {i} at position {i - 1}`)
	end
	check(near(JuiceRules.Rainbow(#colours, colours), colours[1]), "round again after purple")
	check(near(JuiceRules.Rainbow(-1, colours), colours[#colours]), "and backwards")
	check(near(JuiceRules.Rainbow(0.5, colours), colours[1]:Lerp(colours[2], 0.5)), "blended in between")
	check(near(JuiceRules.Rainbow(5.5, colours), colours[6]:Lerp(colours[1], 0.5)), "purple blends back to red")
	check(colours[1].R > colours[1].B and colours[5].B > colours[5].R, "red first, blue fifth")
	check(JuiceRules.HueStep(1, R) == R.Step, "slow tapping: Step a hit")
	check(JuiceRules.HueStep(20, R) == R.FastStep, "fast tapping: FastStep a hit")
	check(R.FastStep >= R.Step, "the hue steps faster at higher tap rates")
	local mid = JuiceRules.HueStep((R.SlowRate + R.FastRate) / 2, R)
	check(mid > R.Step and mid < R.FastStep, "in between, in between")
	check(R.Step >= 0.9 and R.Step <= 1.1, "each new number the next colour")
	check(JuiceRules.TapRate({ 0.1, 0.2, 0.5, 0.9 }, 1, 1) == 4, "four taps in the last second: 4 a second")
	check(JuiceRules.TapRate({ -2, 0.5 }, 1, 1) == 1, "old taps don't count")
	check(JuiceRules.TapRate({}, 1, 1) == 0, "no taps: 0")
	check(near(JuiceRules.NumberColour(2, 0, R), colours[3]), "a number starts at its hue")
	check(near(JuiceRules.NumberColour(2, 1, R), JuiceRules.Rainbow(2 + R.Drift, colours)), "and drifts Drift on")
	check(R.Drift > 0 and R.Drift < 2, "a gentle drift")
	check(R.GoldOutline > 0, "the Crescendo's number has its gold outline")

	-- The numbers stay readable: every rainbow colour is bright against the dark outline (never a dark text)
	for i, colour in colours do
		local luminance = 0.2126 * colour.R + 0.7152 * colour.G + 0.0722 * colour.B
		check(luminance > 0.35, `colour {i} is bright enough on its dark outline`)
	end

	-- Stars and crystal pops at the click: none (stars) or one (pops) with reduced effects, fewer on a phone
	check(JuiceRules.StarCount(0, J, false, false) == J.Stars.Count, "the first note: Count stars")
	check(JuiceRules.StarCount(1, J, false, false) == J.Stars.Count + J.Stars.Extra, "the top note: Extra more")
	check(J.Stars.Count >= 5 and J.Stars.Count + J.Stars.Extra <= 6, "5-6 stars a click")
	check(JuiceRules.StarCount(1, J, true, false) == 0, "reduced effects: no stars")
	check(JuiceRules.StarCount(0, J, false, true) <= JuiceRules.StarCount(0, J, false, false), "a phone: no more stars")
	check(JuiceRules.StarCount(0, J, false, true) < J.Stars.Count, "a phone: fewer stars")
	check(JuiceRules.PopCount(J, false, false) == J.Pops.Count, "a PC: Count pops")
	check(J.Pops.Count >= 1 and J.Pops.Count <= 2, "one or two crystals pop")
	check(JuiceRules.PopCount(J, true, false) <= 1, "reduced effects: at most one")
	check(JuiceRules.PopCount(J, false, true) <= J.Pops.Count, "a phone: no more pops")
	local two = { Pops = { Count = 2 }, Phone = { Pops = 1 } }
	check(JuiceRules.PopCount(two, false, false, 0) == 1, "a low roll: one crystal")
	check(JuiceRules.PopCount(two, false, false, 0.99) == 2, "a high roll: two")
	check(JuiceRules.PopCount(two, false, false, 1) == 2, "a roll of 1 stays within the most")
	check(JuiceRules.PopCount(two, false, true, 0.99) == 1, "a phone's one, whatever the roll")
	check(JuiceRules.PopCount(two, true, false, 0.99) == 1, "reduced effects: one, whatever the roll")
	check(JuiceRules.PopCount({ Pops = { Count = 0 }, Phone = { Pops = 1 } }, false, false, 0.5) == 0, "none set: none")

	-- A popped crystal goes up, comes down to the floor, bounces lower and rests there
	local Pp = J.Pops
	local from, floorY = Vector2.new(100, 100), 100 + Pp.Floor
	local velocity = Vector2.new(Pp.Side, -Pp.Up)
	local highest, landed, secondHighest = math.huge, false, math.huge
	for i = 1, 300 do
		local at = JuiceRules.Bounce(from, velocity, Pp.Gravity, floorY, Pp.Bounce, i / 200)
		check(at.Y <= floorY + 1e-6, "never below the floor")
		if not landed then
			highest = math.min(highest, at.Y)
			landed = at.Y >= floorY - 1e-6 and i > 1
		else
			secondHighest = math.min(secondHighest, at.Y)
		end
	end
	check(highest < from.Y, "it pops up first")
	check(landed, "it reaches the floor")
	check(secondHighest > highest, "the bounce is lower than the pop")
	check(JuiceRules.Bounce(from, velocity, Pp.Gravity, floorY, Pp.Bounce, 5).Y == floorY, "then it rests on the floor")
	check(JuiceRules.Bounce(from, velocity, Pp.Gravity, floorY, Pp.Bounce, 0) == from, "it starts at the click")

	-- The trail: a sparkle every Spacing px along the move, carried over between frames, capped a frame
	local points, carry = JuiceRules.TrailPoints(Vector2.new(0, 0), Vector2.new(100, 0), 16, 0, 10)
	check(#points == 6 and points[1].X == 16, "100 px at 16: six sparkles from 16 px")
	check(math.abs(carry - 4) < 1e-6, "4 px carried to the next frame")
	local more = JuiceRules.TrailPoints(Vector2.new(0, 0), Vector2.new(20, 0), 16, carry, 10)
	check(#more == 1 and math.abs(more[1].X - 12) < 1e-6, "the next one 16 px after the last")
	local capped = JuiceRules.TrailPoints(Vector2.new(0, 0), Vector2.new(1000, 0), 16, 0, J.Trail.PerFrame)
	check(#capped == J.Trail.PerFrame, "at most PerFrame a frame")
	local still, kept = JuiceRules.TrailPoints(Vector2.new(5, 5), Vector2.new(5, 5), 16, 3, 10)
	check(#still == 0 and kept == 3, "no move: none")
	check(J.Phone.TrailSpacing >= J.Trail.Spacing, "a phone: sparkles further apart")
	check(J.Trail.Rate >= 3, "the trail only while tapping fast")

	-- The hit counter: white at first, rainbow as it grows
	local Ct = J.Counter
	check(near(JuiceRules.CounterColour(Ct.From, J), Color3.new(1, 1, 1)), "white when it first shows")
	check(near(JuiceRules.CounterColour(Ct.Full, J), JuiceRules.Rainbow(Ct.Full * Ct.HueStep, colours)), "the full rainbow by Full")
	check(not near(JuiceRules.CounterColour(Ct.Full + 1, J), JuiceRules.CounterColour(Ct.Full, J)), "still moving through the colours")
	check(Ct.Full > Ct.From, "it grows into its colour")

	-- Falling damage numbers: a kick up, then down under gravity, off the bottom; the Crescendo's hangs first
	local F = J.Fall
	local up = JuiceRules.FallOffset(0.05, F.Kick, 0, F.Gravity, 0)
	check(up.Y < 0, "kicked up at first")
	check(JuiceRules.FallOffset(0, F.Kick, F.Drift, F.Gravity, 0) == Vector2.zero, "it starts at the hit")
	local apex = F.Kick / F.Gravity
	check(JuiceRules.FallOffset(apex, F.Kick, 0, F.Gravity, 0).Y <= JuiceRules.FallOffset(apex * 0.5, F.Kick, 0, F.Gravity, 0).Y, "it rises to its top")
	local late = JuiceRules.FallOffset(F.Seconds, F.Kick, 0, F.Gravity, 0)
	check(late.Y > 1080, `it falls off a 1080p screen in its time ({math.floor(late.Y)} px)`)
	check(math.abs(JuiceRules.FallOffset(1, F.Kick, F.Drift, F.Gravity, 0).X - F.Drift) < 1e-6, "it drifts sideways steadily")
	check(JuiceRules.FallOffset(F.Crescendo.Hang, F.Kick, F.Drift, F.Gravity, F.Crescendo.Hang) == Vector2.zero, "the Crescendo's hangs first")
	local normalAt = JuiceRules.FallOffset(0.8, F.Kick, 0, F.Gravity, 0).Y
	local crescendoAt = JuiceRules.FallOffset(0.8, F.Kick, 0, F.Gravity * F.Crescendo.Gravity, F.Crescendo.Hang).Y
	check(crescendoAt < normalAt, "the Crescendo's falls more slowly")
	check(F.Crescendo.Size > 1 and F.Crescendo.Hang > 0 and F.Crescendo.Gravity < 1, "the Crescendo's is bigger, hangs and falls slower")
	check(JuiceRules.FallFade(0, F.FadeFrom) == 0 and JuiceRules.FallFade(F.FadeFrom, F.FadeFrom) == 0, "solid while it falls")
	check(JuiceRules.FallFade(1, F.FadeFrom) == 1, "gone at the end")
	check(F.FadeFrom >= 0.5, "fading only near the end")
	for _, side in { -1, 1 } do
		for _, roll in { 0, 0.5, 1 } do
			local tilt = math.abs(JuiceRules.FallTilt(roll, side, J))
			check(tilt >= F.TiltMin and tilt <= F.TiltMax, `a tilt of {tilt} inside {F.TiltMin}..{F.TiltMax}`)
		end
		check(math.sign(JuiceRules.FallTilt(0.5, side, J)) == side, "tilted either way")
	end
	check(F.TiltMin >= 10 and F.TiltMax <= 15, "about 10-15 degrees")
	check(JuiceRules.FallCap(J, false) == F.Max, "a PC: Max on screen")
	check(JuiceRules.FallCap(J, true) < F.Max, "a phone: fewer")
	check(JuiceRules.FallCap({ Fall = { Max = 0 }, Phone = { Numbers = 0 } }, true) == 1, "always at least one")

	-- The Lab tunes every juice number; each group has sliders, every value is inside its slider's range
	local groups = {}
	for _, entry in SwingConfig.Tunables do
		groups[entry.Group] = (groups[entry.Group] or 0) + 1
		if string.sub(entry.Path, 1, 6) == "Juice." then
			local value = SwingConfig.Defaults[entry.Path]
			check(string.sub(entry.Group, 1, 5) == "Juice", `{entry.Path}: in a Juice group`)
			check(value >= entry.Min and value <= entry.Max, `{entry.Path}: {value} inside {entry.Min}..{entry.Max}`)
		end
	end
	for _, group in SwingConfig.LabGroups do
		check((groups[group] or 0) > 0, `the Lab's {group} group has sliders`)
	end
	for _, path in { "Juice.Grow", "Juice.Ripple.Seconds", "Juice.Ripple.Size", "Juice.Ripple.Sparkles" } do
		check(SwingConfig.TunableByPath[path] ~= nil, `the Lab tunes {path}`)
	end

	return passed
end
