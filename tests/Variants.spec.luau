-- Variants spec: VariantConfig against the design doc's Variants table, and VariantRules (the roll, luck, the combined
-- odds, the formatting, what's protected, the announcements). Run: python tools/run_specs.py Variants
return function(sources)
	local passed = 0
	local function check(condition, message)
		assert(condition, message)
		passed += 1
	end
	local function near(a, b, tolerance)
		return a ~= nil and b ~= nil and math.abs(a - b) <= (tolerance or 1e-12) * math.max(1, math.abs(b))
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
	for _, name in { "LuckConfig", "VariantConfig", "VariantRules" } do
		loadPure(name)
	end
	local V, Config, LuckConfig = modules.VariantRules, modules.VariantConfig, modules.LuckConfig

	-- The doc's table ----------------------------------------------------------------------------------
	local DesignDoc = loadstring(sources.DesignDoc)()
	local doc = DesignDoc.new(sources["GAME_DESIGN.md"])
	local rows = doc:Table({ "Variant", "Chance", "Bonus multiplier" })
	check(#rows == #Config.Variants, "a variant for every row of the doc's table")
	for index, row in rows do
		local variant = Config.Variants[index]
		check(variant.Name == row.Variant, `variant {index} is {row.Variant}`)
		local oneIn = string.match(row.Chance, "1 in ([%d,]+)")
		if oneIn then
			check(variant.OneIn == tonumber((string.gsub(oneIn, ",", ""))), `{row.Variant}: {row.Chance}`)
		else
			check(variant.OneIn == nil and variant.Id == "Normal", "Normal is the rest")
		end
		check(variant.Bonus == tonumber(string.match(row["Bonus multiplier"], "x([%d%.]+)")), `{row.Variant}: {row["Bonus multiplier"]}`)
		check(variant.Tier == index - 1, `{row.Variant} is tier {index - 1}`)
	end

	-- The odds and the roll --------------------------------------------------------------------------
	local plain = V.Odds(1)
	local total = 0
	for _, entry in plain do
		total += entry.Chance
	end
	check(near(total, 1), "the odds add up to 1")
	check(near(V.Chance("Frosted", 1), 1 / 25) and near(V.Chance("AbsoluteZero", 1), 1e-13), "Frosted 1 in 25 ... Absolute Zero 1 in 10 trillion")
	check(near(V.Chance("Crystal", 2), 2 / 500) and near(V.Chance("AbsoluteZero", 3), 3e-13), "luck multiplies every non-Normal variant")
	check(near(V.Chance("Frosted", 50), LuckConfig.Cap / 25), "...capped like luck")
	local lucky = V.Odds(2)
	local luckyTotal = 0
	for _, entry in lucky do
		luckyTotal += entry.Chance
	end
	check(near(luckyTotal, 1) and V.Chance("Normal", 2) < V.Chance("Normal", 1), "...the extra taken from Normal")
	check(V.Roll(0.999999, 1) == "Normal" and V.Roll(0, 1) == "AbsoluteZero", "a high roll is Normal, the lowest the rarest")
	check(V.Roll(0.5e-13, 1) == "AbsoluteZero" and V.Roll(2e-13, 1) == "Eternal", "Absolute Zero takes exactly its 1e-13")
	-- the boundaries: each variant's share in order from the rarest
	local at = 0
	for index = #plain, 2, -1 do
		local entry = plain[index]
		check(V.Roll(at + entry.Chance * 0.5, 1) == entry.Id, `{entry.Id} owns its slice`)
		at += entry.Chance
	end
	check(V.Roll(at + 1e-9, 1) == "Normal", "...and Normal the rest")
	-- Precise: two draws give about 52 bits, enough for 1e-13
	check(V.Precise(0, 0) == 0 and V.Precise(0, 0.5) > 0 and V.Precise(0, 0.5) < 1e-7, "two draws give the tiny values one draw can't")
	check(V.Precise(0.999999999, 0.999999999) < 1, "...and never reach 1")
	-- a big sample: Frosted about 1 in 25
	local rng, frosted, n = Random.new(7), 0, 20000
	for _ = 1, n do
		if V.Roll(V.Precise(rng:NextNumber(), rng:NextNumber()), 1) == "Frosted" then
			frosted += 1
		end
	end
	check(math.abs(frosted / n - 1 / 25) < 0.008, "20,000 rolls: about 1 in 25 Frosted (" .. frosted .. ")")

	-- Odds text ---------------------------------------------------------------------------------------
	check(V.Format(2500) == "1 in 2,500" and V.Format(80000) == "1 in 80,000" and V.Format(211) == "1 in 211", "commas: 1 in 211, 1 in 2,500")
	check(V.Format(50e6) == "1 in 50,000,000" and V.Format(1.2e9) == "1 in 1,200,000,000" and V.Format(1e13) == "1 in 10,000,000,000,000",
		"written in full with commas up to the trillions")
	check(V.Format(4e15) == "1 in 4 quadrillion" and V.Format(4.23e15) == "1 in 4.23 quadrillion" and V.Format(2e21) == "1 in 2 sextillion"
		and V.Format(42.3e18) == "1 in 42.3 quintillion", "then words: 1 in 4.23 quadrillion, 1 in 2 sextillion")
	check(V.FormatFull(2e21) == "1 in 2,000,000,000,000,000,000,000" and V.FormatFull(4.23e15) == "1 in 4,230,000,000,000,000"
		and V.FormatFull(1234) == "1 in 1,234", "FormatFull: every digit with commas at any size")
	check(V.OneIn(1 / 80123) == 80100 and V.OneIn(1 / 4.04e15) == 4.04e15 and V.OneIn(0.2) == 5 and V.OneIn(1 / 211.4) == 211 and V.OneIn(nil) == nil,
		"rounded: whole numbers under 1,000, then 3 significant digits")
	-- the real odds of a result: the creature's x the variant's
	check(V.OneIn((1 / 400) * V.Chance("Aurora", 1)) == 4000000, "a 1 in 400 creature as an Aurora: 1 in 4 million")

	-- What each variant means ---------------------------------------------------------------------------
	check(V.Bonus("Frosted") == 1.5 and V.Bonus(nil) == 1 and V.Bonus("Nope") == 1, "bonus: Frosted x1.5; absent or unknown = Normal x1")
	check(V.IdOf("Aurora") == "Aurora" and V.IdOf("Sparkly") == "Normal" and V.IdOf(nil) == "Normal" and V.IdOf(5) == "Normal", "a saved Variant is cleaned to a known id")
	check(not V.Protected("Normal") and not V.Protected("Frosted") and V.Protected("Crystal") and V.Protected("AbsoluteZero"), "Crystal and up are protected; Frosted is like Normal")
	check(V.Announce("Crystal") == nil and V.Announce("Aurora") == "Server" and V.Announce("Prismatic") == "Server"
		and V.Announce("Celestial") == "Global" and V.Announce("AbsoluteZero") == "Global", "Aurora+ to the server, Celestial+ to every server")
	check(V.Label("Snow Bunny", "Crystal") == "Crystal Snow Bunny" and V.Label("Snow Bunny", "Normal") == "Snow Bunny"
		and V.Label("Seal Pup", "AbsoluteZero") == "Absolute Zero Seal Pup", "the name: \"Crystal Snow Bunny\"")
	for _, variant in Config.Variants do
		if variant.Id ~= "Normal" then
			check(type(variant.Look) == "table" and Config.BadgeColours[variant.Id] ~= nil, `{variant.Id} has a look and a badge colour`)
		end
	end
	return passed
end
