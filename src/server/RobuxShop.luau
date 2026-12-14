--[[
RobuxShop: the shop window's requests, and the startup price check. Server only.

Clients never open Robux prompts themselves. The shop sends an intent on the PurchaseRequest
RemoteFunction; the server checks it, prepares what the receipt will need, and opens Roblox's prompt:
  ("BuyPass", passKey)                 a game pass the player doesn't own yet
  ("Buy", productKey)                  a developer product for themselves
  ("Gift", itemKey, recipientId)       a product or a pass for another player in this server (Gifting.Prepare)
  ("CloseOffer", productKey)           the player closed an offer without buying (the Welcome Back screen's Claim!)
-> { ok, message } for the window's feedback line. The client never sends a price, an amount or an
id. Nothing here grants anything: receipts do (Receipts), and pass ownership (GamePasses).

An item without a real id is never prompted. In Studio it runs a SIMULATED purchase instead
(Receipts.Simulate / a Studio pass override), so the whole flow can be tried before the item is
created on the Creator Hub.
]]
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Analytics = require(script.Parent.Analytics)
local GamePasses = require(script.Parent.GamePasses)
local Gifting = require(script.Parent.Gifting)
local PaidRandomPolicy = require(script.Parent.PaidRandomPolicy)
local PlayerData = require(script.Parent.PlayerData)
local PurchaseRewards = require(script.Parent.PurchaseRewards)
local Receipts = require(script.Parent.Receipts)
local MonetizationConfig = require(ReplicatedStorage.MonetizationConfig)
local MonetizationRules = require(ReplicatedStorage.MonetizationRules)

local RobuxShop = {}

local REQUEST_COOLDOWN = 0.5 -- requests closer together than this are refused
local PROMPT_SECONDS = 30 -- an open prompt blocks the next request until it closes, or this long
local SECONDS_BETWEEN_PRICE_LOOKUPS = 0.25

local lastRequest = {} -- [player] = os.clock()
local lastGiftAt = {} -- [player] = os.clock() their last gift prompt opened
local promptOpenUntil = {} -- [player] = os.clock() when the open-prompt lock ends

local function reply(ok: boolean, message: string)
	return { ok = ok, message = message }
end

local function simulatedNote(decision, entry): string
	local why = if MonetizationConfig.IsLive(entry) then "" else " (no id yet)"
	return if decision == Enum.ProductPurchaseDecision.PurchaseGranted then `Studio: simulated purchase granted{why}` else "Studio: simulated purchase NOT granted (see Output)"
end

local actions = {}

function actions.BuyPass(player: Player, passKey)
	local pass = MonetizationConfig.GetPass(passKey)
	if not pass then
		return reply(false, "Unknown item")
	end
	if GamePasses.Owns(player, pass.Key) then
		return reply(false, `You already own {pass.Name}.`)
	end
	local allowed, problem = PurchaseRewards.CanBuyPass(player, pass) -- (Lucky Ice: a paid random item)
	if not allowed then
		return reply(false, problem or "You can't buy that here.")
	end
	if not MonetizationConfig.IsLive(pass) then
		if RunService:IsStudio() then
			GamePasses.SetStudioOverride(player, pass.Key, true)
			Analytics.RobuxPrompted(player, pass.Key)
			Analytics.RobuxPurchased(player, pass.Key)
			print(`[Purchase] SIMULATED {player.Name} bought the {pass.Name} pass (Studio, no id yet)`)
			return reply(true, `Studio: {pass.Name} given for this session (no pass id yet)`)
		end
		return reply(false, "That isn't on sale yet.")
	end
	promptOpenUntil[player] = os.clock() + PROMPT_SECONDS
	MarketplaceService:PromptGamePassPurchase(player, pass.Id)
	Analytics.RobuxPrompted(player, pass.Key)
	return reply(true, "")
end

-- simulate: Studio's simulated purchase (an item without an id, or the debug menu's "Simulate a purchase").
local function buyProduct(player: Player, product, simulate: boolean)
	-- Don't take Robux for something that can't apply right now.
	local ok, problem = PurchaseRewards.CanGive(player, product, { Prompting = true })
	if not ok then
		return reply(false, problem or "You can't buy that right now.")
	end
	if simulate or not MonetizationConfig.IsLive(product) then
		if RunService:IsStudio() then
			PurchaseRewards.Prompting(player, product)
			local decision, note, purchaseId = Receipts.Simulate(player, product)
			local granted = decision == Enum.ProductPurchaseDecision.PurchaseGranted
			PurchaseRewards.PromptFinished(player, product, granted)
			Analytics.RobuxPrompted(player, product.Key)
			if granted then
				Analytics.RobuxPurchased(player, product.Key)
			end
			local result = reply(granted, `{simulatedNote(decision, product)}: {note}`)
			result.purchaseId = purchaseId -- (the debug menu's duplicate receipt replays it)
			return result
		end
		return reply(false, "That isn't on sale yet.")
	end
	promptOpenUntil[player] = os.clock() + PROMPT_SECONDS
	PurchaseRewards.Prompting(player, product)
	MarketplaceService:PromptProductPurchase(player, product.Id)
	Analytics.RobuxPrompted(player, product.Key)
	return reply(true, "")
end

function actions.Buy(player: Player, productKey)
	local product = MonetizationConfig.GetProduct(productKey)
	if not product then
		return reply(false, "Unknown item")
	end
	return buyProduct(player, product, false)
end

function actions.CloseOffer(player: Player, productKey)
	local product = MonetizationConfig.GetProduct(productKey)
	if not product then
		return reply(false, "Unknown item")
	end
	local ok, message = PurchaseRewards.Close(player, product)
	return reply(ok == true, message or "")
end

-- Studio only (the debug menu): the shop's purchase of a product as a simulated one, prompt hooks included,
-- even for an item with a real id (Studio's own test prompt can't be clicked from a script).
function RobuxShop.SimulatePurchase(player: Player, productKey)
	local product = MonetizationConfig.GetProduct(productKey)
	if not product or not RunService:IsStudio() then
		return reply(false, "Studio only, and a known product")
	end
	return buyProduct(player, product, true)
end

-- Regional prices and gifts (MonetizationRules.GiftPriceAllowed): with Managed Pricing on the gift products, the
-- buyer's price level must be at least the recipient's. The levels are asked fresh for each gift (Roblox: don't
-- keep them beyond a session); a failed call refuses the gift.
local function giftPriceAllowed(player: Player, recipient: Player): boolean
	if not MonetizationConfig.RegionalGiftPricing then
		return true
	end
	local levels = {}
	local ok, result = pcall(MarketplaceService.GetUsersPriceLevelsAsync, MarketplaceService, { player.UserId, recipient.UserId })
	if ok and type(result) == "table" then
		for _, info in result do
			if type(info) == "table" and type(info.UserId) == "number" then
				levels[info.UserId] = info.PriceLevel
			end
		end
	else
		warn(`[Gift] price levels unavailable, gift refused: {tostring(result)}`)
	end
	local allowed = MonetizationRules.GiftPriceAllowed(true, levels[player.UserId], levels[recipient.UserId])
	if not allowed then
		print(`[Gift] {player.Name} -> {recipient.Name} refused: price levels {tostring(levels[player.UserId])} < {tostring(levels[recipient.UserId])}`)
	end
	return allowed
end

function actions.Gift(player: Player, productKey, recipientId)
	local product = MonetizationConfig.GetGiftable(productKey) -- a product, or a pass
	if not product or type(recipientId) ~= "number" or recipientId % 1 ~= 0 or math.abs(recipientId) >= 2 ^ 53 then
		return reply(false, "Pick a player to gift to.")
	end
	local recipient = Players:GetPlayerByUserId(recipientId)
	if not recipient then
		return reply(false, "That player isn't in this server any more.")
	end
	if MonetizationConfig.IsPaidRandom(product) and not PaidRandomPolicy.IsAllowed(player) then
		return reply(false, PaidRandomPolicy.REFUSED)
	end
	local simulate = not MonetizationConfig.IsGiftLive(product)
	if simulate and not RunService:IsStudio() then
		return reply(false, "Gifting that isn't on sale yet.")
	end
	if not MonetizationRules.GiftRequestReady(lastGiftAt[player], os.clock()) then
		return reply(false, "Wait a moment before starting another gift.")
	end
	if not giftPriceAllowed(player, recipient) then
		return reply(false, `You can't gift to {recipient.DisplayName}: Robux prices differ between your regions.`)
	end
	promptOpenUntil[player] = os.clock() + PROMPT_SECONDS
	local ok, message = Gifting.Prepare(player, product, recipient)
	if not ok then
		promptOpenUntil[player] = nil
		return reply(false, message or "The gift couldn't be started.")
	end
	lastGiftAt[player] = os.clock()
	if simulate then
		promptOpenUntil[player] = nil
		Gifting.PromptFinished(player, product, true)
		local decision, note = Receipts.Simulate(player, product, { gift = true })
		Analytics.RobuxPrompted(player, product.Key)
		if decision == Enum.ProductPurchaseDecision.PurchaseGranted then
			Analytics.RobuxPurchased(player, product.Key)
		end
		return reply(decision == Enum.ProductPurchaseDecision.PurchaseGranted, `{simulatedNote(decision, { Id = product.GiftId })}: {note}`)
	end
	if player.Parent == Players then
		MarketplaceService:PromptProductPurchase(player, product.GiftId)
		Analytics.RobuxPrompted(player, product.Key)
	end
	return reply(true, "")
end

local function onRequest(player: Player, action, key, extra)
	local handler = type(action) == "string" and actions[action]
	if not handler or type(key) ~= "string" or #key > 32 then
		return reply(false, "Unknown request")
	end
	local now = os.clock()
	if now - (lastRequest[player] or -math.huge) < REQUEST_COOLDOWN then
		return reply(false, "Too fast")
	end
	lastRequest[player] = now
	if now < (promptOpenUntil[player] or -math.huge) then
		return reply(false, "Finish the purchase window that's open first.")
	end
	if not PlayerData.IsReady(player) then
		return reply(false, "Your data is still loading.")
	end
	return handler(player, key, extra)
end

-- At server start this asks Roblox about every configured id and warns about a wrong id, an item that
-- isn't for sale, or a Creator Hub default price (UserBasePriceInRobux) that differs from ExpectedPrice.
-- What a player is charged can be lower than the default (their Roblox Plus discount, a regional price):
-- the UI shows each player their own price (PriceCache), so a discount is only noted, never a problem.
-- (On a Studio server the account asked about is the developer's.) It only reads and warns; nothing waits for it.
local function priceCheck()
	local entries, hidden = MonetizationConfig.AllPriced()
	local problems, discounted, discounts = 0, 0, {}
	for _, entry in entries do
		local infoType = if entry.InfoType == "GamePass" then Enum.InfoType.GamePass else Enum.InfoType.Product
		local ok, info = pcall(MarketplaceService.GetProductInfoAsync, MarketplaceService, entry.Id, infoType)
		local problem
		if not ok or typeof(info) ~= "table" then
			problem = `id {entry.Id} was not found as a {entry.InfoType} ({tostring(info)})`
		elseif info.IsForSale == false or type(info.PriceInRobux) ~= "number" then
			problem = "is not for sale on the Creator Hub"
		else
			local base = if type(info.UserBasePriceInRobux) == "number" then info.UserBasePriceInRobux else info.PriceInRobux
			if base ~= entry.ExpectedPrice then
				problem = `costs {base} Robux on the Creator Hub, but MonetizationConfig expects {entry.ExpectedPrice}`
			elseif info.PriceInRobux ~= base then
				discounted += 1
				for _, discount in (if type(info.PriceDiscountDetails) == "table" then info.PriceDiscountDetails else {}) do
					if type(discount) == "table" then
						discounts[`{tostring(discount.Type)} {tostring(discount.Percent)}%`] = true
					end
				end
			end
		end
		if problem then
			problems += 1
			warn(`[PriceCheck] {entry.Label}: {problem}`)
		end
		task.wait(SECONDS_BETWEEN_PRICE_LOOKUPS)
	end
	if discounted > 0 then
		local names = {}
		for name in discounts do
			table.insert(names, name)
		end
		table.sort(names)
		print(`[PriceCheck] {discounted} items cost this account less than the default price ({table.concat(names, ", ")}): players see and pay their own price`)
	end
	local summary = `[PriceCheck] {#entries} items checked, {problems} problems, {hidden} hidden (no id yet)`
	if problems > 0 then
		warn(summary)
	else
		print(summary)
	end
end

function RobuxShop.Start()
	local remote = ReplicatedStorage:WaitForChild("PurchaseRequest") :: RemoteFunction
	remote.OnServerInvoke = onRequest

	-- Prompt results. Never grant here: only receipts (and pass ownership) grant.
	MarketplaceService.PromptProductPurchaseFinished:Connect(function(userId, productId, purchased)
		local player = Players:GetPlayerByUserId(userId)
		if not player then
			return
		end
		promptOpenUntil[player] = nil
		local kind, product = MonetizationConfig.FindByProductId(productId)
		if purchased and product then
			Analytics.RobuxPurchased(player, product.Key)
		end
		if kind == "Gift" then
			Gifting.PromptFinished(player, product, purchased)
		elseif kind == "Product" then
			PurchaseRewards.PromptFinished(player, product, purchased)
		end
	end)
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, gamePassId, purchased)
		promptOpenUntil[player] = nil -- GamePasses handles the purchase itself
		local pass = purchased and MonetizationConfig.GetPassById(gamePassId)
		if pass then
			Analytics.RobuxPurchased(player, pass.Key)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastRequest[player], promptOpenUntil[player], lastGiftAt[player] = nil, nil, nil
	end)
	task.spawn(priceCheck)
end

return RobuxShop
