--[[
PriceCache (client): every Robux price the game shows comes from here, and it is Roblox's price for THIS
player: MarketplaceService:GetProductInfoAsync's PriceInRobux, asked on the player's own client, after
their own discounts (a Roblox Plus subscription's 10%) and their regional price if Managed Pricing is
on. That is exactly what Roblox's purchase prompt charges. MonetizationConfig.ExpectedPrice (the Creator
Hub's default price) is shown only when Roblox can't be asked (the lookup failed), or in Studio for an
item with no id yet. Never show an ExpectedPrice anywhere else: tests/Prices.spec.luau fails on it.

  PriceCache.Watch(item, kind, show)
    item: a MonetizationConfig pass or product.
    kind: "Pass" (a game pass for yourself), "Product" (a developer product for yourself) or "Gift"
          (the item's gift product, for someone else).
    show(price: number?) runs at once with the price known, or nil while it loads (PriceCache.Text
    shows "..."), and again when it arrives (or with the fallback if the lookup failed) or a later
    check finds it changed.

Every price is asked once when the player joins (Prefetch, all at once: Roblox batches them), kept for
RefreshSeconds and asked again the next time it is shown after that; a failed lookup is tried again
after RetrySeconds.
]]
local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MonetizationConfig = require(ReplicatedStorage:WaitForChild("MonetizationConfig"))

local PriceCache = {}

PriceCache.RefreshSeconds = 300
PriceCache.RetrySeconds = 15

-- ["Product:123"] = { price, at, failedAt, loading, waiting = { { show, shown } } }
local entries = {}

-- The id, the kind of lookup and the config's price for an item bought as `kind`.
local function target(item, kind: string): (number?, Enum.InfoType, number)
	if kind == "Gift" then
		return item.GiftId, Enum.InfoType.Product, item.ExpectedPrice
	elseif kind == "Pass" then
		return item.Id, Enum.InfoType.GamePass, item.ExpectedPrice
	end
	return item.Id, Enum.InfoType.Product, item.ExpectedPrice
end

local function lookup(entry, id: number, infoType: Enum.InfoType, fallback: number)
	entry.loading = true
	task.spawn(function()
		local ok, info = pcall(MarketplaceService.GetProductInfoAsync, MarketplaceService, id, infoType)
		entry.loading = false
		if ok and typeof(info) == "table" and type(info.PriceInRobux) == "number" then
			entry.price, entry.at, entry.failedAt = info.PriceInRobux, os.clock(), nil
		else
			entry.failedAt = os.clock()
		end
		-- a failed lookup keeps the price it had (an older answer from Roblox), else the config's
		local price = entry.price or fallback
		local waiting = entry.waiting
		entry.waiting = {}
		for _, watcher in waiting do
			if watcher.shown ~= price then
				task.spawn(watcher.show, price)
			end
		end
	end)
end

function PriceCache.Watch(item, kind: string, show: (number?) -> ())
	local id, infoType, fallback = target(item, kind)
	if type(id) ~= "number" or id <= 0 then
		show(fallback) -- (Studio only: an item with no id yet is never shown in a live game)
		return
	end
	local key = infoType.Name .. ":" .. tostring(id)
	local entry = entries[key]
	if not entry then
		entry = { loading = false, waiting = {} }
		entries[key] = entry
	end
	local now = os.clock()
	local recentlyFailed = entry.failedAt ~= nil and now - entry.failedAt < PriceCache.RetrySeconds
	local shown = entry.price
	if shown == nil and entry.failedAt ~= nil then
		shown = fallback -- (Roblox couldn't answer last time: the config's price until it does)
	end
	show(shown)
	local fresh = entry.price ~= nil and now - entry.at < PriceCache.RefreshSeconds
	if fresh or recentlyFailed then
		return
	end
	table.insert(entry.waiting, { show = show, shown = shown })
	if not entry.loading then
		lookup(entry, id, infoType, fallback)
	end
end

-- A price as a button shows it: the number, or "..." while Roblox's answer is on its way.
function PriceCache.Text(price: number?): string
	return if type(price) == "number" then tostring(price) else "..."
end

-- Asks Roblox for every price at once, so the shop's buttons have theirs when it first opens.
function PriceCache.Prefetch()
	local function ignore() end
	for _, product in MonetizationConfig.Products do
		PriceCache.Watch(product, "Product", ignore)
		if not product.NoGift then
			PriceCache.Watch(product, "Gift", ignore)
		end
	end
	for _, pass in MonetizationConfig.Passes do
		PriceCache.Watch(pass, "Pass", ignore)
		PriceCache.Watch(pass, "Gift", ignore)
	end
end

task.defer(PriceCache.Prefetch)

return PriceCache
