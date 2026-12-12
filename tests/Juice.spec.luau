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

	-- The Crescendo burst: a gentle bloom (no strong flash), confetti within the sprites' pool of 48
	local Cb = J.Crescendo
	check(Cb.Bloom <= 1 and Cb.BloomSeconds <= 0.6, "the bloom pulse is quick and gentle")
	check(math.max(Cb.Confetti, Cb.BigConfetti) <= 40, "the confetti fits the pool of 48 sprites")
	check(Cb.RingTransparency >= 0.1, "the shockwave is a see-through ring")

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
