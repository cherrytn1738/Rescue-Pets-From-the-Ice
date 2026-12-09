-- SwingConfig spec: each tool family's swing (variants, keyframes, timing, impact, grip) and the fast-tapping rules
-- (PickSwing.client).
return function(sources)
	local passed = 0
	local function check(condition, message)
		assert(condition, message)
		passed += 1
	end

	-- (SwingConfig finds its tuning beside it, as in ReplicatedStorage)
	local beside = { SwingTuning = assert(loadstring(sources.SwingTuning, "SwingTuning"))() }
	local function loadSwingConfig()
		local chunk = assert(loadstring(sources.SwingConfig, "SwingConfig"))
		setfenv(chunk, setmetatable({
			script = { Parent = beside },
			require = function(module)
				return module
			end,
		}, { __index = getfenv(1) }))
		return chunk()
	end
	local SwingConfig = loadSwingConfig()
	local BuildingConfig = assert(loadstring(sources.BuildingConfig))()
	local chunk = assert(loadstring(sources.UpgradeConfig, "UpgradeConfig"))
	setfenv(chunk, setmetatable({
		script = { Parent = { BuildingConfig = BuildingConfig } },
		require = function(module)
			return module
		end,
	}, { __index = getfenv(1) }))
	local UpgradeConfig = chunk()

	-- Every tool's family has a swing; the five families all appear
	check(#SwingConfig.FamilyOrder == 5, "five families")
	for _, tool in UpgradeConfig.Tools do
		check(SwingConfig.Families[tool.Family] ~= nil, tool.Name .. ": its family (" .. tool.Family .. ") has a swing")
	end

	local function checkAnimation(name, length)
		local frames = SwingConfig.R15[name]
		check(type(frames) == "table" and #frames >= 3, name .. " has keyframes")
		local time = -1
		for _, frame in frames do
			check(frame.Time > time and frame.Time <= length + 1e-6, name .. ": keyframes in order, inside the swing")
			time = frame.Time
			for part, entry in frame.Poses do
				check(SwingConfig.R15Parents[part] ~= nil, `{name}: {part} is a joint in the R15 tree`)
				check(type(entry[1]) == "number" and type(entry[2]) == "number" and type(entry[3]) == "number", `{name}: {part} has three angles`)
				check(typeof(SwingConfig.PoseCFrame(entry)) == "CFrame", `{name}: {part} makes a CFrame`)
			end
		end
		check(frames[1].Time == 0 and math.abs(frames[#frames].Time - length) < 1e-6, name .. " starts at 0 and lasts the whole swing")
		local id = SwingConfig.AnimationIds.R15[name]
		check(type(id) == "number" and id >= 0 and id % 1 == 0, name .. " has an animation id (0 = not uploaded)")
		return frames
	end

	for _, familyName in SwingConfig.FamilyOrder do
		local family = SwingConfig.Families[familyName]
		check(#family.Variants >= 2 and #family.Variants <= 3, familyName .. ": two or three variants")
		check(family.WindUpEnd < family.ImpactAt and family.ImpactAt < family.Length, familyName .. ": wind-up, then the strike, then the rest")
		check(family.Nudge.Strength > 0 and family.Nudge.Strength < 0.5, familyName .. ": the camera nudge stays small")
		check(family.Impact.Chips > 0 and family.Impact.ChipSize > 0 and family.Impact.Sparks > 0, familyName .. ": an impact burst")
		check(typeof(family.Grip) == "CFrame", familyName .. ": a grip")

		-- Variants take turns: never the same twice running, every one comes up
		local seen, previous = {}, nil
		for _ = 1, 9 do
			local nextOne = SwingConfig.NextVariant(family, previous)
			check(nextOne ~= previous, familyName .. ": the same variant never plays twice running")
			seen[nextOne] = true
			previous = nextOne
		end
		for _, name in family.Variants do
			check(seen[name], familyName .. ": " .. name .. " comes up in turn")
		end

		-- Fast tapping speeds the swing up instead of queueing; a slow tap plays at normal speed
		check(SwingConfig.SpeedFor(family, nil) == 1 and SwingConfig.SpeedFor(family, family.Length + 1) == 1, familyName .. ": an unhurried tap, normal speed")
		check(SwingConfig.SpeedFor(family, family.Length / 2) > 1, familyName .. ": a tap halfway through a swing, faster")
		check(SwingConfig.SpeedFor(family, 0.01) == family.MaxSpeed and family.MaxSpeed <= 3, familyName .. ": very fast tapping is capped at MaxSpeed")
		local last = 0
		for _, gap in { 0.5, 0.3, 0.2, 0.1, 0.05 } do
			local speed = SwingConfig.SpeedFor(family, gap)
			check(speed >= last, familyName .. ": quicker taps never play slower")
			last = speed
		end

		-- The keyframes: in order, inside the swing, starting and ending at the hold, the strike at ImpactAt
		for _, name in family.Variants do
			local frames = checkAnimation(name, family.Length)
			local first, final = frames[1].Poses, frames[#frames].Poses
			for part, entry in first do
				local other = final[part]
				check(other and other[1] == entry[1] and other[2] == entry[2] and other[3] == entry[3], `{name}: {part} ends where it starts (the hold)`)
			end
			local strike = false
			for _, frame in frames do
				if math.abs(frame.Time - family.ImpactAt) < 1e-6 then
					strike = true
				end
			end
			check(strike, name .. " has its strike keyframe at ImpactAt (the camera nudge)")
			check(frames[1].Poses.LeftUpperLeg == nil, name .. " leaves the legs free (the family's Dip bends the knees)")
		end
		local dip = SwingConfig.R15[family.Dip]
		check(dip ~= nil and dip[1].Poses.LeftUpperLeg ~= nil, familyName .. ": its dip moves the legs")
		checkAnimation(family.Dip, SwingConfig.LengthOf(family.Dip))
	end

	-- The family feel: the hammer is slower and hits harder, the sword quicker, swords trail
	local families = SwingConfig.Families
	check(families.Hammer.Length > families.Pick.Length and families.Hammer.ImpactAt > families.Pick.ImpactAt, "the hammer winds up slower")
	check(families.Hammer.Nudge.Strength > families.Pick.Nudge.Strength and families.Hammer.Impact.Chips > families.Pick.Impact.Chips
		and families.Hammer.Impact.ChipSize > 1, "...and lands a bigger impact (a stronger nudge, chunkier chips)")
	check(families.Sword.Length < families.Pick.Length and #families.Sword.Variants == 3 and families.Sword.Trail, "the sword: a quick 3-hit combo with a trail")
	check(families.Sword.Variants[1] == "SlashRight" and families.Sword.Variants[2] == "SlashLeft" and families.Sword.Variants[3] == "SlashOverhead", "...right, left, overhead")
	check(families.Axe.Variants[1] == "ChopLeft" and families.Axe.Variants[2] == "ChopRight", "the axe chops alternate left and right")
	check(SwingConfig.Family("NoSuchFamily") == families.Pick and SwingConfig.Family(nil) == families.Pick, "an unknown family swings like a pick")
	check(SwingConfig.BitSpin.Speed > 0 and SwingConfig.BitSpin.Seconds > 0 and SwingConfig.BitSpin.Seconds < 1, "a drill bit spins briefly on the hit")

	-- Weightier swings: tiers 1-10 the family's own, 11-13 a stronger step, 14-18 the heavy version of the same moves
	local weights = SwingConfig.Weights
	check(weights.Strong.FromTier == 11 and weights.Heavy.FromTier == 14, "the strong step from tier 11, the heavy swing from tier 14")
	for _, tool in UpgradeConfig.Tools do
		local swing = SwingConfig.Swing(tool.Family, tool.Tier)
		local expected = if tool.Tier >= 14 then "Heavy" elseif tool.Tier >= 11 then "Strong" else "Normal"
		check(swing.Weight == expected, `{tool.Name} (tier {tool.Tier}) swings {expected}`)
		check(swing.Grip == SwingConfig.Families[tool.Family].Grip, tool.Name .. ": held with its family's grip")
	end
	for _, familyName in SwingConfig.FamilyOrder do
		local family = SwingConfig.Families[familyName]
		local strong, heavy = family.Strong, family.Heavy
		check(strong.Variants == family.Variants and strong.Length == family.Length, familyName .. ": the strong step plays the same animations")
		check(strong.Nudge.Strength > family.Nudge.Strength and strong.Impact.Chips > family.Impact.Chips, familyName .. ": ...with a stronger nudge and impact")
		check(#heavy.Variants == #family.Variants, familyName .. ": a heavy version of every variant")
		for index, name in heavy.Variants do
			check(name == family.Variants[index] .. "Heavy", familyName .. ": " .. name .. " is the heavy " .. family.Variants[index])
		end
		check(heavy.Length > family.Length and heavy.WindUpEnd > family.WindUpEnd and heavy.ImpactAt > family.ImpactAt,
			familyName .. ": the heavy swing winds up longer")
		check(heavy.WindUpEnd < heavy.ImpactAt and heavy.ImpactAt < heavy.Length, familyName .. ": heavy: wind-up, strike, rest")
		check(heavy.Length / heavy.MaxSpeed <= family.Length / family.MaxSpeed + 1e-6,
			familyName .. ": the quickest heavy swing is as quick as the family's (tapping speed never changes)")
		check(SwingConfig.SpeedFor(heavy, heavy.Length / 2) > 1, familyName .. ": a tap halfway through a heavy swing cuts in, faster")
		check(heavy.Nudge.Strength > strong.Nudge.Strength and heavy.Nudge.Strength < 0.5, familyName .. ": the heavy nudge is the strongest, still small")
		check(heavy.Impact.Chips > strong.Impact.Chips and heavy.Impact.ChipSize > family.Impact.ChipSize and heavy.Impact.Sparks > family.Impact.Sparks,
			familyName .. ": the heavy impact burst is the biggest")
		for index, name in heavy.Variants do
			local frames = checkAnimation(name, heavy.Length)
			local normal = SwingConfig.R15[family.Variants[index]]
			check(#frames == #normal + 1, name .. ": the same keyframes, plus the hang at the top")
			local strike = false
			for _, frame in frames do
				if math.abs(frame.Time - heavy.ImpactAt) < 1e-6 then
					strike = true
				end
			end
			check(strike, name .. " has its strike keyframe at its ImpactAt")
			-- the wind-up reaches further back: the arm turns more from the hold at the top than in the normal swing
			local function reachAt(set, time)
				for _, frame in set do
					if math.abs(frame.Time - time) < 1e-6 then
						return math.abs(frame.Poses.RightUpperArm[1] - set[1].Poses.RightUpperArm[1])
					end
				end
				return 0
			end
			check(reachAt(frames, family.WindUpEnd * weights.Heavy.Stretch) > reachAt(normal, family.WindUpEnd), name .. ": a bigger wind-up")
		end
		local dip = SwingConfig.R15[heavy.Dip]
		check(dip ~= nil and dip[1].Poses.LeftUpperLeg ~= nil, familyName .. ": its heavy dip moves the legs")
		checkAnimation(heavy.Dip, SwingConfig.LengthOf(heavy.Dip))
	end

	-- The Swing Lab's numbers (SWING_SPEC section 12): every tunable is a real number of SwingConfig, in its range
	local tunables = SwingConfig.Tunables
	check(#tunables >= 20, "the Lab tunes timing, hit, trail, rhythm and weight numbers")
	for _, entry in tunables do
		local value = SwingConfig.Defaults[entry.Path]
		check(type(value) == "number", `{entry.Path}: a number in SwingConfig`)
		check(entry.Min < entry.Max and entry.Step > 0, `{entry.Path}: a range and a step`)
		check(value >= entry.Min - 1e-9 and value <= entry.Max + 1e-9, `{entry.Path}: its own value ({value}) is inside its slider's range`)
		check(type(entry.Label) == "string" and table.find({ "Timing", "Hit", "Trail", "Rhythm", "Weight" }, entry.Group) ~= nil, `{entry.Path}: a label and a group`)
		check(SwingConfig.TunableByPath[entry.Path] == entry, `{entry.Path}: found by its path`)
	end
	for _, familyName in SwingConfig.FamilyOrder do
		check(SwingConfig.TunableByPath[`Families.{familyName}.Phases.Strike`] ~= nil, `the Lab tunes {familyName}'s timing`)
	end
	-- the saved tuning (SwingTuning.luau, written by tools/swing_lab_save.py) only holds tunable numbers, in range
	for path, value in beside.SwingTuning.Values do
		check(SwingConfig.TunableByPath[path] ~= nil, `SwingTuning: {path} is a number the Lab tunes`)
		check(SwingConfig.Clean(path, value) == value, `SwingTuning: {path} = {value} is inside its range`)
	end
	for name, id in beside.SwingTuning.AnimationIds do
		check(type(id) == "number" and id > 0 and id % 1 == 0, `SwingTuning: {name}'s animation id is an asset id`)
	end

	-- Apply: a change moves the swing's times and retimes its poses; the rest of the swing stays as it was
	local lab = loadSwingConfig()
	local pick = lab.Families.Pick
	local windUp, contactBefore = pick.WindUpEnd, pick.ImpactAt
	local before = lab.R15.Overhead
	check(lab.Get("Families.Pick.Phases.Strike") == SwingConfig.Defaults["Families.Pick.Phases.Strike"] or next(beside.SwingTuning.Values) ~= nil,
		"a fresh SwingConfig starts on its own numbers (or the saved tuning)")
	local skipped = lab.Apply({ ["Families.Pick.Phases.Strike"] = lab.Get("Families.Pick.Phases.Strike") + 0.05, ["Nonsense.Path"] = 3 })
	check(#skipped == 1 and skipped[1] == "Nonsense.Path", "an unknown path is left out (and named)")
	check(math.abs(pick.ImpactAt - (contactBefore + 0.05)) < 1e-9 and math.abs(pick.WindUpEnd - windUp) < 1e-9, "a longer strike: the contact comes 50 ms later, the wind-up is the same")
	local after = lab.R15.Overhead
	check(#after == #before, "retimed, not re-posed: the same keyframes")
	local hitAt = false
	for index, frame in after do
		check(frame.Poses == before[index].Poses, "...with the same poses")
		if before[index].Time <= windUp + 1e-9 then
			check(math.abs(frame.Time - before[index].Time) < 1e-9, "...the wind-up's keyframes where they were")
		end
		if math.abs(before[index].Time - contactBefore) < 1e-6 then
			hitAt = math.abs(frame.Time - pick.ImpactAt) < 1e-6
		end
	end
	check(hitAt, "...the strike's keyframe on the new contact")
	check(math.abs(after[#after].Time - pick.Length) < 1e-9, "...and the last keyframe on the swing's end")
	check(math.abs(pick.Heavy.ImpactAt - (pick.ImpactAt * lab.Weights.Heavy.Stretch + lab.Weights.Heavy.Hang)) < 1e-9, "the heavy swing follows it")
	lab.Apply({ ["Families.Pick.Nudge.Strength"] = 99, ["Rhythm.BufferSize"] = 2.4 })
	check(pick.Nudge.Strength == 1 and lab.Rhythm.BufferSize == 2, "a value is kept inside its range and on a whole step")
	check(lab.Families.Pick.Strong.Nudge.Strength > pick.Nudge.Strength, "the strong step is worked out again from it")

	return passed
end
