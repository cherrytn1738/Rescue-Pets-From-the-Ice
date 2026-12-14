-- Prices spec: every Robux price on screen is the player's own price from Roblox (PriceCache), never a number
-- written into the game. Roblox charges each player their own price (a Roblox Plus subscriber pays 10% less;
-- Managed Pricing can set regional prices), so a hard-coded or config price on a button can differ from what the
-- purchase prompt charges.
--  1. A scan of every source under src/ (comments left out): no ExpectedPrice outside the config, PriceCache and
--     the server's price check; no "R$" or "<number> Robux" text; no price set from a number literal; every script
--     that draws a price (a buy button, an offer's price, the Robux icon) takes it from PriceCache.Watch.
--  2. PriceCache with a fake MarketplaceService: nil ("...") while it loads, Roblox's price for the player (not the
--     config's), the config's only after a failed lookup, refreshed after RefreshSeconds, retried after RetrySeconds.
--  3. MonetizationRules.GiftPriceAllowed: gifts and regional prices (price arbitrage).
-- Run: python tools/run_specs.py Prices
return function(sources)
	local passed = 0
	local function check(condition, message)
		assert(condition, message)
		passed += 1
	end

	-- 1. The scan -------------------------------------------------------------------------------------------------

	-- The code of a source without its comments (a "--" inside a string cuts the rest of that line: rare, and it can
	-- only hide text, never invent a problem).
	local function codeOf(text: string): string
		text = string.gsub(text, "%-%-%[(=*)%[.-%]%1%]", "")
		local lines = {}
		for line in string.gmatch(text .. "\n", "(.-)\n") do
			local cut = string.find(line, "--", 1, true)
			table.insert(lines, if cut then string.sub(line, 1, cut - 1) else line)
		end
		return table.concat(lines, "\n")
	end

	-- Where a Robux price may be named in code at all.
	local MAY_NAME_EXPECTED = {
		MonetizationConfig = true, -- (the items)
		PriceCache = true, -- (the fallback when Roblox can't answer)
		RobuxShop = true, -- (the server's start-up price check)
		Receipts = true, -- (Studio's simulated receipt)
	}
	local MAY_ASK_ROBLOX = { PriceCache = true, RobuxShop = true }
	local DRAWS_PRICES = { "ShowcaseKit%.BuyButton%(", "ShowcaseKit%.OfferPrice%(", "Assets%.Robux" }
	local DEFINES_KIT = { ShowcaseKit = true }

	local function problemsIn(name: string, text: string): { string }
		local found = {}
		local code = codeOf(text)
		local base = string.gsub(name, "%.client$", "")
		base = string.gsub(base, "%.server$", "")
		if string.find(code, "ExpectedPrice", 1, true) and not MAY_NAME_EXPECTED[base] then
			table.insert(found, `{name} shows ExpectedPrice (the config's price): use PriceCache.Watch`)
		end
		if (string.find(code, "PriceInRobux", 1, true) or string.find(code, "GetProductInfo", 1, true)) and not MAY_ASK_ROBLOX[base] then
			table.insert(found, `{name} reads a price from Roblox itself: use PriceCache.Watch (cached, the player's own price)`)
		end
		if string.find(code, "R$", 1, true) then
			table.insert(found, `{name} writes "R$" text: a price label must come from PriceCache.Watch`)
		end
		if (string.find(code, "%d%s*Robux") or string.find(code, "}%s*Robux")) and not MAY_NAME_EXPECTED[base] then
			table.insert(found, `{name} writes "<number> Robux" text: a price must come from PriceCache.Watch`)
		end
		if string.find(code, "[sS]etPrice%(%s*%d") or string.find(code, "[sS]etPrice%([^\n%)]-,%s*[\"'`]%d") then
			table.insert(found, `{name} sets a price from a number literal`)
		end
		if not DEFINES_KIT[base] then
			for _, pattern in DRAWS_PRICES do
				if string.find(code, pattern) and not string.find(code, "PriceCache.Watch(", 1, true) then
					table.insert(found, `{name} draws a price ({pattern}) without PriceCache.Watch`)
				end
			end
		end
		return found
	end

	-- the scanner itself: it catches each kind of hard-coded price, and passes the right way
	local bad = {
		ExpectedBad = "label.Text = tostring(pass.ExpectedPrice)",
		DollarBad = 'label.Text = "R$ 349"',
		RobuxBad = 'label.Text = "349 Robux"',
		LiteralBad = 'setPrice("Buy", "349", true)',
		OfferBad = "local row, setPrice = ShowcaseKit.OfferPrice(button)\nsetPrice(29)",
		RobloxBad = "local info = MarketplaceService:GetProductInfoAsync(1, Enum.InfoType.Product)",
	}
	for name, text in bad do
		check(#problemsIn(name, text) > 0, `the scan catches {name}: {text}`)
	end
	local good = 'local button, setPrice = ShowcaseKit.BuyButton(box)\n'
		.. 'PriceCache.Watch(entry, "Product", function(price) setPrice("Buy", PriceCache.Text(price), true) end)\n'
		.. '-- a comment may say "ONLY R$29" or ExpectedPrice\n--[[ and R$ 99 here too ]]\nsetPrice("Gold", "OWNED")'
	check(#problemsIn("GoodWindow.client", good) == 0, "the scan passes a price from PriceCache.Watch (comments ignored)")

	-- every game source (the specs' own sources and the docs left out)
	local NOT_GAME = { FakeDataStore = true, DesignDoc = true }
	local scanned, all = 0, {}
	for name, text in sources do
		if string.match(name, "Spec$") or string.match(name, "%.md$") or NOT_GAME[name] then
			continue
		end
		scanned += 1
		for _, problem in problemsIn(name, text) do
			table.insert(all, problem)
		end
	end
	check(scanned > 50, `the scan saw the game's sources ({scanned})`)
	check(#all == 0, "hard-coded Robux prices in the UI:\n" .. table.concat(all, "\n"))
	check(string.find(codeOf(sources.ShopWindow), "PriceCache.Watch(", 1, true) ~= nil, "the shop's buy and gift buttons use PriceCache.Watch")
	for _, name in { "LuckWindow", "ShatterOffer", "OfflineEarningsPopup", "PetsWindow" } do
		check(string.find(codeOf(sources[name]), "PriceCache.Watch(", 1, true) ~= nil, `{name} shows its price through PriceCache.Watch`)
	end

	-- 2. PriceCache ---------------------------------------------------------------------------------------------

	local clock = 0
	local calls = {} -- { id, infoType }
	local answers = {} -- [id] = price | "fail"
	local queued = {} -- lookups waiting to finish (they yield in the game)
	local fakeMarket = {}
	function fakeMarket.GetProductInfoAsync(_, id, infoType)
		table.insert(calls, { id = id, infoType = infoType })
		local answer = answers[id]
		if answer == "fail" or answer == nil then
			error("HTTP 500 (fake)")
		end
		return { PriceInRobux = answer, UserBasePriceInRobux = answer + 2, IsForSale = true }
	end
	local config = {
		Products = {
			{ Key = "Pouch", Id = 101, GiftId = 102, ExpectedPrice = 29 },
			{ Key = "Back", Id = 103, GiftId = 0, NoGift = true, ExpectedPrice = 19 },
			{ Key = "NoIdYet", Id = 0, GiftId = 0, ExpectedPrice = 49 },
		},
		Passes = { { Key = "Squad", Id = 201, GiftId = 202, ExpectedPrice = 699 } },
	}
	local deferred = {}
	local fakeTask = {
		spawn = function(f, ...)
			if f == nil then
				return
			end
			-- a lookup yields in the game: hold it until the spec lets it finish; callbacks run at once
			local args = table.pack(...)
			table.insert(queued, function()
				f(table.unpack(args, 1, args.n))
			end)
		end,
		defer = function(f)
			table.insert(deferred, f)
		end,
	}
	local chunk = assert(loadstring(sources.PriceCache, "PriceCache"))
	setfenv(chunk, setmetatable({
		game = { GetService = function(_, service)
			if service == "MarketplaceService" then
				return fakeMarket
			end
			return { WaitForChild = function()
				return config
			end }
		end },
		require = function(module)
			return module
		end,
		task = fakeTask,
		os = { clock = function()
			return clock
		end },
	}, { __index = getfenv(1) }))
	local PriceCache = chunk()
	check(#deferred == 1, "PriceCache asks for every price once the client has loaded (Prefetch, deferred)")
	-- run everything queued (lookups, then the callbacks they spawn)
	local function finish()
		while #queued > 0 do
			table.remove(queued, 1)()
		end
	end
	local function watcher()
		local seen = {}
		return seen, function(price)
			table.insert(seen, price == nil and "nil" or price)
		end
	end

	local pouch, squad, back, noId = config.Products[1], config.Passes[1], config.Products[2], config.Products[3]
	answers[101], answers[102], answers[201], answers[202], answers[103] = 27, 27, 630, 630, "fail"

	local seen, show = watcher()
	PriceCache.Watch(pouch, "Product", show)
	check(seen[1] == "nil" and #seen == 1, "before Roblox answers: nil (the button says ...), never the config's price")
	local seenToo, showToo = watcher()
	PriceCache.Watch(pouch, "Product", showToo)
	finish()
	check(#calls == 1 and calls[1].id == 101 and calls[1].infoType == Enum.InfoType.Product, "two watchers while it loads share one lookup, by the product's Id")
	check(seen[2] == 27 and seenToo[2] == 27, "then Roblox's price for this player (27 with Roblox Plus), not ExpectedPrice (29)")
	check(PriceCache.Text(nil) == "..." and PriceCache.Text(27) == "27", "Text: ... while loading, the number after")

	seen, show = watcher()
	clock = 100
	PriceCache.Watch(pouch, "Product", show)
	finish()
	check(#seen == 1 and seen[1] == 27 and #calls == 1, "within RefreshSeconds: the cached price at once, no new lookup")

	clock = PriceCache.RefreshSeconds + 1
	answers[101] = 25
	seen, show = watcher()
	PriceCache.Watch(pouch, "Product", show)
	check(seen[1] == 27, "after RefreshSeconds: the price it had, at once...")
	finish()
	check(#calls == 2 and seen[2] == 25, "...then asked again, and the new price shown when it changed")
	clock += PriceCache.RefreshSeconds + 1
	seen, show = watcher()
	PriceCache.Watch(pouch, "Product", show)
	finish()
	check(#calls == 3 and #seen == 1, "a refresh that finds the same price doesn't show it again")

	seen, show = watcher()
	PriceCache.Watch(pouch, "Gift", show)
	finish()
	check(calls[#calls].id == 102 and calls[#calls].infoType == Enum.InfoType.Product and seen[2] == 27, "a gift: the gift product's own price (GiftId, a developer product)")
	seen, show = watcher()
	PriceCache.Watch(squad, "Pass", show)
	finish()
	check(calls[#calls].id == 201 and calls[#calls].infoType == Enum.InfoType.GamePass and seen[2] == 630, "a pass for yourself: the game pass's price (Id, GamePass)")

	local before = #calls
	seen, show = watcher()
	PriceCache.Watch(back, "Product", show)
	finish()
	check(#calls == before + 1 and seen[1] == "nil" and seen[2] == 19, "a failed lookup: then (only then) the config's price")
	seen, show = watcher()
	clock += 1
	PriceCache.Watch(back, "Product", show)
	finish()
	check(#calls == before + 1 and #seen == 1 and seen[1] == 19, "within RetrySeconds of a failure: the fallback at once, Roblox not asked again")
	clock += PriceCache.RetrySeconds
	answers[103] = 18
	seen, show = watcher()
	PriceCache.Watch(back, "Product", show)
	finish()
	check(#calls == before + 2 and seen[2] == 18, "after RetrySeconds it asks again, and Roblox's price replaces the fallback")
	clock += PriceCache.RefreshSeconds + 1
	answers[103] = "fail"
	seen, show = watcher()
	PriceCache.Watch(back, "Product", show)
	finish()
	check(#seen == 1 and seen[1] == 18, "a refresh that fails keeps Roblox's last price (not the config's)")

	before = #calls
	seen, show = watcher()
	PriceCache.Watch(noId, "Product", show)
	finish()
	check(#calls == before and seen[1] == 49, "an item with no id yet (Studio only): its config price, Roblox not asked")

	-- Prefetch on a fresh copy: one lookup per item and gift twin with an id (none for NoGift, none for id 0)
	calls, queued, deferred = {}, {}, {}
	clock = 0
	local fresh = chunk()
	fresh.Prefetch()
	finish()
	local keys = {}
	for _, call in calls do
		keys[call.infoType.Name .. ":" .. call.id] = true
	end
	check(#calls == 5 and keys["Product:101"] and keys["Product:102"] and keys["Product:103"] and keys["GamePass:201"] and keys["Product:202"],
		"Prefetch asks once for every product, gift product and pass with an id")

	-- 3. Gifts and regional prices ----------------------------------------------------------------------------

	local loaded = assert(loadstring(sources.MonetizationRules, "MonetizationRules"))
	local Rules = loaded()
	check(Rules.GiftPriceAllowed(false, nil, nil), "no regional prices on the gift products: every gift is allowed")
	check(Rules.GiftPriceAllowed(true, 1000, 1000), "regional: the same price level may gift")
	check(Rules.GiftPriceAllowed(true, 1000, 400), "regional: a dearer region may gift to a cheaper one")
	check(not Rules.GiftPriceAllowed(true, 400, 1000), "regional: a cheaper region may not gift to a dearer one (price arbitrage)")
	check(not Rules.GiftPriceAllowed(true, nil, 1000) and not Rules.GiftPriceAllowed(true, 1000, nil), "regional: a level that couldn't be read refuses (fail closed)")
	check(string.find(sources.MonetizationConfig, "MonetizationConfig.RegionalGiftPricing = false", 1, true) ~= nil,
		"RegionalGiftPricing is false: no item had Managed Pricing on (2026-12-13); set it true BEFORE enabling regional prices on a gift product")
	check(string.find(codeOf(sources.RobuxShop), "giftPriceAllowed(player, recipient)", 1, true) ~= nil, "the server checks the price levels before a gift's prompt")

	return passed
end
