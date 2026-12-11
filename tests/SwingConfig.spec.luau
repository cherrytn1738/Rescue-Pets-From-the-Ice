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
		check(type(frames) == "table" and #frames >= 2, name .. " has keyframes")
		local time = -1
		for _, frame in frames do
			check(frame.Time > time and frame.Time <= length + 1e-6, name .. ": keyframes in order, inside the swing")
			time = frame.Time
			check(frame.Ease == "In" or frame.Ease == "Out" or frame.Ease == "InOut", name .. ": an easing for every keyframe")
			for part, entry in frame.Poses do
				check(SwingConfig.R15Parents[part] ~= nil, `{name}: {part} is a joint in the R15 tree`)
				check(type(entry[1]) == "number" and type(entry[2]) == "number" and type(entry[3]) == "number", `{name}: {part} has three angles`)
				check(typeof(SwingConfig.PoseCFrame(entry)) == "CFrame", `{name}: {part} makes a CFrame`)
			end
		end
		check(frames[1].Time == 0 and math.abs(frames[#frames].Time - length) < 1e-6, name .. " starts at 0 and lasts the whole swing")
		local id = SwingConfig.AnimationIds.R15[name] or 0
		check(type(id) == "number" and id >= 0 and id % 1 == 0, name .. " has an animation id or none yet (0)")
		return frames
	end
	local function same(a, b)
		return a and b and a[1] == b[1] and a[2] == b[2] and a[3] == b[3]
	end
	local function phase(frames, name)
		for _, frame in frames do
			if frame.Phase == name then
				return frame
			end
		end
		return nil
	end
	local function hasMarker(frame, name)
		return frame ~= nil and frame.Markers ~= nil and table.find(frame.Markers, name) ~= nil
	end
	local LEGS = { "LowerTorso", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot" }
	-- A swing and its stance: the hold at both ends, the strike's markers, the elbow nearly straight at contact, the
	-- torso inside the family's bend, the legs left to the stance, the stance's keyframes on the swing's times.
	local function checkSwing(name, family, familyName, length, impactAt, windUpEnd)
		local frames = checkAnimation(name, length)
		local hold = SwingConfig.Holds[familyName]
		for part, entry in hold do
			check(same(frames[1].Poses[part], entry) and same(frames[#frames].Poses[part], entry), `{name}: {part} starts and ends exactly on the hold`)
		end
		local contact = phase(frames, "Contact")
		check(contact ~= nil and math.abs(contact.Time - impactAt) < 1e-6, name .. " has its contact keyframe at ImpactAt")
		check(hasMarker(contact, "Contact"), name .. ": a Contact marker on it")
		local strikeStart = nil
		for _, frame in frames do
			if hasMarker(frame, "StrikeStart") then
				strikeStart = frame
			end
		end
		check(strikeStart ~= nil and math.abs(strikeStart.Time - windUpEnd) < 1e-6, name .. ": a StrikeStart marker where the wind-up ends")
		check(contact.Poses.RightLowerArm[1] <= 10, `{name}: the elbow nearly straight at contact ({contact.Poses.RightLowerArm[1]} deg, at most 10)`)
		for _, frame in frames do
			local torso = frame.Poses.UpperTorso
			check(torso[1] <= family.Bend.Back + 1e-6 and torso[1] >= -family.Bend.Forward - 1e-6,
				`{name} at {frame.Time}: the torso inside its bend ({torso[1]}: {family.Bend.Back} back, {family.Bend.Forward} forward)`)
			for _, leg in LEGS do
				check(frame.Poses[leg] == nil, `{name}: {leg} left to the stance (walking legs stay free)`)
			end
		end
		local top = phase(frames, "Top")
		check(top and top.Poses.UpperTorso[1] > 0, name .. ": the chest opens (leans back) at the top of the wind-up, no forward curl")
		check(contact.Poses.UpperTorso[1] < 0, name .. ": a slight forward lean at contact")
		local stanceName = SwingConfig.StanceOf(name)
		local stance = checkAnimation(stanceName, length)
		check(#stance == #frames, stanceName .. ": a keyframe for each of the swing's")
		for index, frame in stance do
			check(math.abs(frame.Time - frames[index].Time) < 1e-9, stanceName .. ": on the swing's times")
			check(frame.Poses.LowerTorso ~= nil and frame.Poses.RightUpperArm == nil and frame.Poses.UpperTorso == nil, stanceName .. ": the pelvis and legs only")
		end
		for _, leg in LEGS do
			check(same(stance[1].Poses[leg], SwingConfig.StanceRest[leg]) and same(stance[#stance].Poses[leg], SwingConfig.StanceRest[leg]),
				`{stanceName}: {leg} starts and ends at rest`)
		end
		local turn = phase(stance, "Top").Poses.LowerTorso[2]
		check(math.abs(turn) >= 5, `{stanceName}: the pelvis turns into the wind-up ({turn} deg)`)
		-- The hips sink into the swing from Roblox's standing idle, never rise above it, and are lowest at contact
		local rest = SwingConfig.StanceRest.LowerTorso.Move[2]
		local contactY = phase(stance, "Contact").Poses.LowerTorso.Move[2]
		check(contactY < rest - 0.01, `{stanceName}: the knees drop into the hit ({contactY} under the rest {rest})`)
		for _, frame in stance do
			local y = frame.Poses.LowerTorso.Move[2]
			check(y <= rest + 1e-6, `{stanceName} at {frame.Time}: the hips never above the idle's ({y} against {rest})`)
			check(y >= contactY - 1e-6, `{stanceName} at {frame.Time}: the hips lowest at contact ({y} against {contactY})`)
		end
		return frames, stance
	end

	-- The stances start from Roblox's default R15 idle (its average pose: the knees bent, the pelvis 0.094 down)
	check(math.abs(SwingConfig.StanceRest.LowerTorso.Move[2] + 0.094) < 0.005, "the stance rests in the idle's crouch")

	for _, familyName in SwingConfig.FamilyOrder do
		local family = SwingConfig.Families[familyName]
		check(#family.Variants >= 2 and #family.Variants <= 3, familyName .. ": two or three variants")
		check(family.WindUpEnd < family.ImpactAt and family.ImpactAt < family.Length, familyName .. ": wind-up, then the strike, then the rest")
		check(family.Nudge.Strength > 0 and family.Nudge.Strength < 0.5, familyName .. ": the camera nudge stays small")
		check(family.Nudge.Roll >= 0 and family.Nudge.Roll <= 1, familyName .. ": a small roll kick (at most a degree at tier 1)")
		check(family.HitStop >= 0.03 and family.HitStop <= 0.045, familyName .. ": the hit-stop 30-45 ms at tier 1 (section 5)")
		for _, variant in family.Variants do
			local d = family.Strikes[variant]
			check(d ~= nil and Vector3.new(d[1], d[2], d[3]).Magnitude > 0.5, `{variant}: a strike direction for the camera's kick`)
		end
		check(family.Impact.Chips > 0 and family.Impact.ChipSize > 0 and family.Impact.Sparks > 0, familyName .. ": an impact burst")
		check(typeof(family.Grip) == "CFrame", familyName .. ": a grip")
		check(family.Timing.Contact == family.ImpactAt and family.Timing.WindUp == family.WindUpEnd
			and math.abs(family.Timing.Length - (family.Length + family.HitStop)) < 1e-9, familyName .. ": the runtime timing is the track's plus the hit-stop")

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

		-- The fast chops (section 7): Left and Right, 100 ms, contact at 55 ms, upper body only; each ends on the other's
		-- first pose (its Ready), so a run of chops never cuts in
		local fastSettings = SwingConfig.Rhythm.Fast
		check(family.Fast and family.Fast.Length == fastSettings.Length and family.Fast.ImpactAt == fastSettings.WindUp + fastSettings.Strike,
			familyName .. ": the fast chops' timeline")
		check(math.abs(family.Fast.ImpactAt - 0.055) < 1e-9 and math.abs(family.Fast.Length - 0.1) < 1e-9, familyName .. ": a chop's contact at 55 ms, 100 ms long")
		for _, sides in { { "Left", "Right" }, { "Right", "Left" } } do
			local name, otherName = family.Fast[sides[1]], family.Fast[sides[2]]
			local chop, other = SwingConfig.R15[name], SwingConfig.R15[otherName]
			check(chop ~= nil and other ~= nil and #chop == 4, name .. ": a chop (ready, top, contact, end)")
			if chop and other then
				check(same(chop[#chop].Poses.RightUpperArm, other[1].Poses.RightUpperArm) and same(chop[#chop].Poses.UpperTorso, other[1].Poses.UpperTorso),
					name .. ": ends on " .. otherName .. "'s ready pose")
				check(math.abs(phase(chop, "Contact").Time - family.Fast.ImpactAt) < 1e-9, name .. ": its Contact keyframe at the contact")
				for _, frame in chop do
					check(frame.Poses.LowerTorso == nil and frame.Poses.RightUpperLeg == nil, name .. ": upper body only (the legs stay free)")
					local torso = frame.Poses.UpperTorso
					check(torso[1] <= family.Bend.Back + 1e-6 and torso[1] >= -family.Bend.Forward - 1e-6, name .. ": the torso inside the family's bend")
				end
				check(table.find(phase(chop, "Contact").Markers or {}, "Contact") ~= nil, name .. ": a Contact marker")
			end
		end

		for _, name in family.Variants do
			checkSwing(name, family, familyName, family.Length, family.ImpactAt, family.WindUpEnd)
		end
		-- the hold: the right arm of the family's hold, looped (every swing starts and ends on it)
		local hold = SwingConfig.R15[family.Hold]
		check(SwingConfig.IsHold(family.Hold) and hold ~= nil and #hold == 2, familyName .. ": a hold loop")
		for _, part in { "RightUpperArm", "RightLowerArm", "RightHand" } do
			check(same(hold[1].Poses[part], SwingConfig.Holds[familyName][part]) and same(hold[2].Poses[part], SwingConfig.Holds[familyName][part]),
				`{familyName}'s hold loop: {part} as the swings' hold`)
		end
		check(hold[1].Poses.LeftUpperArm == nil and hold[1].Poses.UpperTorso == nil, familyName .. "'s hold loop: the right arm only (walking moves the rest)")
	end
	check(SwingConfig.Families.Hammer.Phases.Hang == 0.02 and phase(SwingConfig.R15.Slam, "Hang") ~= nil, "the hammer hangs 20 ms at the top of its wind-up")
	check(math.abs(phase(SwingConfig.R15.Slam, "Hang").Time - phase(SwingConfig.R15.Slam, "Top").Time - 0.02) < 1e-9, "...a keyframe at the top, one 20 ms on")
	check(phase(SwingConfig.R15.Overhead, "Hang") == nil, "the pick doesn't hang")
	check(SwingConfig.Families.Sword.Grip == CFrame.Angles(math.rad(50), 0, 0), "the sword's blade tilted 40 degrees up from the forearm")
	check(SwingConfig.Families.Spear.Grip == CFrame.new(0, -0.25, 0) * CFrame.Angles(math.rad(90), 0, 0), "the spear held 0.25 studs further back along its shaft")
	check(SwingConfig.EasingStyle == "CubicV2", "CubicV2 easing (the legacy Cubic runs In and Out the wrong way round)")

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

	-- Weight by tier (section 8): every tier swings its family's moves, its Heavy pose set blended in by w (0 at tier 1,
	-- 1 at tier 18), on the same timeline; slower and stronger come from the curve (SwingRules spec)
	local weights = SwingConfig.Weights
	for _, tool in UpgradeConfig.Tools do
		local swing, blend = SwingConfig.Swing(tool.Family, tool.Tier)
		check(swing == SwingConfig.Families[tool.Family], `{tool.Name} (tier {tool.Tier}) swings its family's moves`)
		check(math.abs(blend - (tool.Tier - 1) / 17) < 1e-9, `{tool.Name}: the Heavy set blended in at {(tool.Tier - 1) / 17}`)
		check(swing.Grip == SwingConfig.Families[tool.Family].Grip, tool.Name .. ": held with its family's grip")
	end
	check(select(2, SwingConfig.Swing("Sword", 19)) == 1 and select(2, SwingConfig.Swing("Axe", 20)) == 1, "the exclusive tools' tiers: the Heavy set alone")
	for _, familyName in SwingConfig.FamilyOrder do
		local family = SwingConfig.Families[familyName]
		local heavy = family.Heavy
		check(#heavy.Variants == #family.Variants, familyName .. ": a Heavy set of every variant")
		check(heavy.ImpactAt == family.ImpactAt and heavy.Length == family.Length, familyName .. ": the Heavy set on the variants' own timeline (they blend)")
		check(family.ImpactAt * (1 + SwingConfig.Weight.Playback) <= 0.145, `{familyName}: the contact at most 145 ms after the click at tier 18`)
		for index, name in heavy.Variants do
			check(name == family.Variants[index] .. "Heavy", familyName .. ": " .. name .. " is the heavy " .. family.Variants[index])
			local frames = checkSwing(name, family, familyName, family.Length, family.ImpactAt, family.WindUpEnd)
			local normal = SwingConfig.R15[family.Variants[index]]
			check(#frames == #normal, name .. ": the same keyframes as the light swing")
			for i, frame in frames do
				check(math.abs(frame.Time - normal[i].Time) < 1e-9, name .. ": at the same times (they blend)")
			end
			local contact, normalContact = phase(frames, "Contact").Poses, phase(normal, "Contact").Poses
			for part, entry in normalContact do
				check(same(contact[part], entry), `{name}: {part} at contact as the light swing (the tool still lands on the ice)`)
			end
			-- the wind-up reaches further: the arm turns more from the contact at the top than in the light swing
			local function reach(set)
				local at = phase(set, "Top").Poses.RightUpperArm
				local hit = phase(set, "Contact").Poses.RightUpperArm
				return math.abs(at[1] - hit[1]) + math.abs(at[2] - hit[2]) + math.abs(at[3] - hit[3])
			end
			check(reach(frames) > reach(normal), name .. ": a bigger wind-up")
			local heavyStance = SwingConfig.R15[SwingConfig.StanceOf(name)]
			local lightStance = SwingConfig.R15[SwingConfig.StanceOf(family.Variants[index])]
			check(math.abs(phase(heavyStance, "Top").Poses.LowerTorso[2]) > math.abs(phase(lightStance, "Top").Poses.LowerTorso[2]), name .. ": the hips turn further")
			check(phase(heavyStance, "Contact").Poses.LowerTorso.Move[2] < phase(lightStance, "Contact").Poses.LowerTorso.Move[2], name .. ": the knees drop deeper")
		end
	end

	-- The finisher (section 10): each family's Finisher, its own variant's moves with a bigger wind-up, a hang at the top
	-- and the contact Later after the family's (the pick at 110 ms at tier 1); the same contact pose (the tool lands on
	-- the ice), the hold at both ends, the torso in its bend, a deeper stance
	local finish = SwingConfig.Finisher
	check(finish.Arc.Pick == 1.4 and finish.Arc.Hammer == 1.4 and finish.Arc.Axe == 1.4 and finish.Arc.Sword == 1.4 and finish.Arc.Spear == 1.15,
		"the finisher: x1.4 arc (the spear's draw-back x1.15: further would reach the chest)")
	check(finish.Hang == 0.025 and finish.Later == 0.035, "...a 25 ms hang, contact 35 ms later")
	check(finish.Variants.Sword == "SlashRight", "...the sword's is its SlashRight sweep (the overhead's hilt met the head)")
	check(finish.HitStop == 0.11 and finish.HitStopPerWeight == 0.05 and finish.Nudge == 2.5, "...a 110 ms (+50 ms x w) hit-stop, the nudge x2.5")
	check(finish.Fov.Degrees == 4 and finish.Fov.Seconds == 0.15 and finish.ConfirmSeconds == 0.5, "...a -4 degree FOV punch over 150 ms; 0.5 s to confirm")
	check(math.abs(SwingConfig.Families.Pick.Finisher.ImpactAt - 0.11) < 1e-6, "the pick's finisher makes contact at 110 ms at tier 1")
	for _, familyName in SwingConfig.FamilyOrder do
		local family = SwingConfig.Families[familyName]
		local finisher = family.Finisher
		check(finisher and finisher.Name == familyName .. "Finisher" and finisher.Stance == familyName .. "FinisherStance", familyName .. ": a finisher and its stance")
		check(table.find(family.Variants, finisher.Variant) ~= nil, `{familyName}: the finisher is its {finisher.Variant}, bigger`)
		check(math.abs(finisher.ImpactAt - (family.ImpactAt + finish.Later)) < 1e-6 and math.abs(finisher.Length - (family.Length + finish.Later)) < 1e-6,
			familyName .. ": the finisher's contact (and end) Later after the family's")
		local frames, stance = checkSwing(finisher.Name, family, familyName, finisher.Length, finisher.ImpactAt, finisher.WindUpEnd)
		local top, hang = phase(frames, "Top"), phase(frames, "Hang")
		check(hang ~= nil and math.abs(hang.Time - top.Time - finish.Hang) < 1e-6 and math.abs(hang.Time - finisher.WindUpEnd) < 1e-6,
			familyName .. "'s finisher: it hangs at the top for the Hang, the strike starting at its end")
		local light = SwingConfig.R15[finisher.Variant]
		for part, entry in phase(light, "Contact").Poses do
			check(same(phase(frames, "Contact").Poses[part], entry), `{finisher.Name}: {part} at contact as its variant's (the tool still lands on the ice)`)
		end
		local function reach(set)
			local at = phase(set, "Top").Poses.RightUpperArm
			local hit = phase(set, "Contact").Poses.RightUpperArm
			return math.abs(at[1] - hit[1]) + math.abs(at[2] - hit[2]) + math.abs(at[3] - hit[3])
		end
		check(reach(frames) > reach(SwingConfig.R15[finisher.Variant .. "Heavy"]), finisher.Name .. ": a bigger wind-up than even the heavy swing's")
		check(phase(stance, "Contact").Poses.LowerTorso.Move[2] < phase(SwingConfig.R15[finisher.Variant .. "Stance"], "Contact").Poses.LowerTorso.Move[2],
			finisher.Name .. ": the knees drop deeper")
		check(finisher.ImpactAt * (1 + SwingConfig.Weight.Playback) <= 0.2, `{familyName}: the finisher's contact within 200 ms of the click at tier 18`)
	end

	-- The Swing Lab's numbers (SWING_SPEC section 12): every tunable is a real number of SwingConfig, in its range
	local tunables = SwingConfig.Tunables
	check(#tunables >= 20, "the Lab tunes timing, hit, trail, rhythm and weight numbers")
	for _, entry in tunables do
		local value = SwingConfig.Defaults[entry.Path]
		check(type(value) == "number", `{entry.Path}: a number in SwingConfig`)
		check(entry.Min < entry.Max and entry.Step > 0, `{entry.Path}: a range and a step`)
		check(value >= entry.Min - 1e-9 and value <= entry.Max + 1e-9, `{entry.Path}: its own value ({value}) is inside its slider's range`)
		check(type(entry.Label) == "string" and table.find({ "Timing", "Body", "Hit", "Trail", "Rhythm", "Weight", "Finisher", "Streak" }, entry.Group) ~= nil, `{entry.Path}: a label and a group`)
		check(SwingConfig.TunableByPath[entry.Path] == entry, `{entry.Path}: found by its path`)
	end
	for _, familyName in SwingConfig.FamilyOrder do
		check(SwingConfig.TunableByPath[`Families.{familyName}.Phases.Strike`] ~= nil, `the Lab tunes {familyName}'s timing`)
		check(SwingConfig.TunableByPath[`Families.{familyName}.Body.Arc`] ~= nil, `the Lab tunes {familyName}'s arc`)
	end
	check(SwingConfig.TunableByPath["Families.Hammer.Phases.Hang"].Family == "Hammer", "the Lab tunes the hammer's hang (the hammer's own slider)")
	-- the saved tuning (SwingTuning.luau, written by tools/swing_lab_save.py) only holds tunable numbers, in range
	for path, value in beside.SwingTuning.Values do
		check(SwingConfig.TunableByPath[path] ~= nil, `SwingTuning: {path} is a number the Lab tunes`)
		check(SwingConfig.Clean(path, value) == value, `SwingTuning: {path} = {value} is inside its range`)
	end
	for name, id in beside.SwingTuning.AnimationIds do
		check(type(id) == "number" and id > 0 and id % 1 == 0, `SwingTuning: {name}'s animation id is an asset id`)
		check(SwingConfig.R15[name] ~= nil, `SwingTuning: {name} is one of the swings' animations`)
	end
	-- step 13 (2026-12-10): every animation uploaded; the 24 variants keep their old upload as the fallback
	local animations, olds = 0, 0
	for name in SwingConfig.R15 do
		animations += 1
		check((beside.SwingTuning.AnimationIds[name] or 0) > 0 and SwingConfig.AnimationIds.R15[name] == beside.SwingTuning.AnimationIds[name],
			`{name}: its upload is the one SwingConfig plays`)
	end
	for name, id in SwingConfig.AnimationIds.Old do
		olds += 1
		check(id > 0 and id ~= SwingConfig.AnimationIds.R15[name], `{name}: its old upload is a fallback, not the new one`)
	end
	check(animations == 73 and olds == 24, `73 animations uploaded (the variants Light and Heavy, chops, finishers, stances, holds), 24 old fallbacks ({animations}, {olds})`)
	check(SwingConfig.StudioBuildsPoses == false, "Studio plays the uploads (the poses are uploaded)")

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
	check(math.abs(pick.Heavy.ImpactAt - pick.ImpactAt) < 1e-9 and math.abs(phase(lab.R15.OverheadHeavy, "Contact").Time - pick.ImpactAt) < 1e-9,
		"the Heavy set follows it")
	local stance = lab.R15.OverheadStance
	check(math.abs(stance[#stance].Time - pick.Length) < 1e-9 and math.abs(phase(stance, "Contact").Time - pick.ImpactAt) < 1e-9, "...and so does the stance")
	-- a bigger arc: the top turns further from the contact pose, the contact stays where it was
	local topBefore = phase(lab.R15.Overhead, "Top").Poses.RightUpperArm[1]
	local contactArm = phase(lab.R15.Overhead, "Contact").Poses.RightUpperArm[1]
	lab.Apply({ ["Families.Pick.Body.Arc"] = 1.2 })
	local topAfter = phase(lab.R15.Overhead, "Top").Poses.RightUpperArm[1]
	check(math.abs((topAfter - contactArm) - (topBefore - contactArm) * 1.2) < 1e-6, "Body.Arc 1.2: the wind-up turns 20% further from the contact")
	check(phase(lab.R15.Overhead, "Contact").Poses.RightUpperArm[1] == contactArm, "...the contact unchanged")
	lab.Apply({ ["Families.Pick.Body.Hip"] = 0 })
	check(phase(lab.R15.OverheadStance, "Top").Poses.LowerTorso[2] == 0, "Body.Hip 0: no pelvis turn")
	lab.Apply({ ["Families.Pick.Nudge.Strength"] = 99, ["Rhythm.BufferSize"] = 2.4 })
	check(pick.Nudge.Strength == 1 and lab.Rhythm.BufferSize == 2, "a value is kept inside its range and on a whole step")
	local finisherContact = lab.Families.Pick.Finisher.ImpactAt
	lab.Apply({ ["Finisher.Later"] = 0.05 })
	check(math.abs(lab.Families.Pick.Finisher.ImpactAt - (finisherContact + 0.015)) < 1e-6
		and math.abs(phase(lab.R15.PickFinisher, "Contact").Time - lab.Families.Pick.Finisher.ImpactAt) < 1e-6, "Finisher.Later: the finisher's contact moves with it")
	local topHeavy = phase(lab.R15.OverheadHeavy, "Top").Poses.RightUpperArm[1]
	lab.Apply({ ["Weights.Heavy.Arc"] = 1.3 })
	check(math.abs(phase(lab.R15.OverheadHeavy, "Top").Poses.RightUpperArm[1] - contactArm) > math.abs(topHeavy - contactArm),
		"Weights.Heavy.Arc: the Heavy set's wind-up is worked out again from it")

	-- Other players' swings (section 11): half the chips, within reach of their block; 4 a second each, 12 in all,
	-- every second fast chop (SoundRules.OtherSwings: tests/SoundRules.spec.luau)
	local others = SwingConfig.Others
	check(others.Chips == 0.5 and others.Reach == 1.5 and others.PerPlayer == 4 and others.Total == 12 and others.ChopEvery == 2,
		"others' contacts: half the chips, 4 a second each, 12 in all, every second fast chop")
	-- Auto Pick (section 11): quieter, the ride window and its wait, the face check
	local auto = SwingConfig.AutoPick
	check(auto.Db < 0 and auto.RideWait < auto.RideWindow and auto.FaceDot > 0 and auto.FaceDot < 1, "Auto Pick: quieter, rides wait less than the window, a facing check")

	return passed
end
