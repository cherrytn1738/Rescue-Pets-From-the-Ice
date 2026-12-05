-- The Upgrades panel (docs/GAME_DESIGN.md, "Screens" and "Upgrades in detail"): a grid of square
-- upgrade tiles sorted by price, dimmed until affordable, with an Owned tab. The list is the next tier
-- of each upgrade line (EconomyRules.UpgradeList); the server checks every unlock rule and price
-- (BuyUpgrade). Picture-first: each tile leads with a big icon (UITheme.Icons, rendered from the game's models: the
-- tool, the building with an up-arrow badge, Frost Touch, the ice upgrades; without the picture, its kind's emoji) and a
-- big number (EconomyRules.Badge: "30/tap", "x2", "+10%", "-1 s"), its name small under it, and the price on its button.
-- The bottom line shows your crystals, or for a few seconds the answer to a purchase.
-- The Tools tab shows all 18 tools in order, each owned one with its tap damage big ("30/tap"): the one in your hand
-- says EQUIPPED, every other one you own this run has an EQUIP button (the EquipTool remote: the server checks you own
-- it and swaps the tool in your hand); then the next one (its price, or the block level it waits for, and a buy button),
-- and dark silhouettes of the later ones with their price. The Owned tab shows an empty crate ("Nothing yet") until something is bought this run.
-- The Tools tab starts with the Exclusive section: the daily calendar's exclusive tools (UpgradeConfig.ExclusiveTools),
-- each with an EXCLUSIVE sticker, the damage it hits with (the best tool owned: "= your best"), and EQUIP once won
-- (EquipTool with its id), EQUIPPED while held, or "DAILY DAY 6/7" until won.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EconomyRules = require(ReplicatedStorage.EconomyRules)
local NumberFormat = require(ReplicatedStorage.NumberFormat)
local ShowcaseKit = require(ReplicatedStorage.ShowcaseKit)
local UIKit = require(ReplicatedStorage.UIKit)
local UpgradeConfig = require(ReplicatedStorage.UpgradeConfig)
local ClientState = require(script.Parent.ClientState)

local remote = ReplicatedStorage:WaitForChild("BuyUpgrade") :: RemoteFunction
local equipRemote = ReplicatedStorage:WaitForChild("EquipTool") :: RemoteFunction
local Colors = UIKit.Colors

local TILE = 196
local SHORT = 420 -- a window shorter than this (a landscape phone): compact tiles, so a whole row shows with its buttons
local MIN_NAME = 18 -- a compact tile's name never smaller (13.5 px at a phone's 0.75 window scale)
local KIND_LOOK = {
	Tool = { Emoji = "⛏️", Palette = "Teal" },
	FrostTouch = { Emoji = "❄️", Palette = "Aurora" },
	Building = { Emoji = "🏗️", Palette = "Orange" },
	Ice = { Emoji = "💎", Palette = "Purple" },
	Exclusive = { Emoji = "⚔️", Palette = "Aurora" }, -- (the daily calendar's tools)
}

local MESSAGE_SECONDS = 3
local messageUntil = 0

-- The icon key (UITheme.Icons) for an upgrade, and whether the up-arrow badge goes on it.
local function iconFor(upgrade): (string, boolean)
	if upgrade.Kind == "Tool" or upgrade.Kind == "Exclusive" then
		return "Tool" .. tostring(upgrade.Tier), false
	elseif upgrade.Kind == "FrostTouch" then
		return "FrostTouch", false
	elseif upgrade.Kind == "Building" then
		return "Building_" .. tostring(upgrade.Building), true
	end
	return tostring(upgrade.Upgrade), false
end

local view = "Shop"
local tabs, grid, gridLayout, feedback, empty, emptyPicture, emptyText
local compact = false
local placeTile
local tiles = {}
local busy = false

local window = ShowcaseKit.Window("UpgradesWindow", "Upgrades", {
	width = 940,
	height = 640,
	onLayout = function(width, height)
		tabs.frame.Position, tabs.frame.Size = UDim2.fromOffset(0, 0), UDim2.fromOffset(width, 56)
		feedback.Position, feedback.Size = UDim2.fromOffset(0, height - 30), UDim2.fromOffset(width, 28)
		grid.Position, grid.Size = UDim2.fromOffset(0, 64), UDim2.fromOffset(width, height - 100)
		-- the empty crate fits what's left above the bottom line
		local room = height - 110
		local picture = math.clamp(room - 56, 60, 170)
		empty.Position, empty.Size = UDim2.fromOffset(0, 70), UDim2.fromOffset(width, room)
		emptyPicture.Position, emptyPicture.Size = UDim2.new(0.5, 0, 0, picture / 2 + 2), UDim2.fromOffset(picture, picture)
		emptyText.Position, emptyText.Size = UDim2.fromOffset(0, picture + 6), UDim2.new(1, 0, 0, 40)
		local short = height < SHORT
		if short ~= compact then
			compact = short
			gridLayout.CellSize = UDim2.fromOffset(TILE, if compact then 188 else TILE + 30)
			for _, tile in tiles do
				placeTile(tile)
			end
		end
	end,
})
local content = window.content

local refresh
tabs = UIKit.Tabs(content, { { Id = "Shop", Name = "UPGRADES", Width = 190 }, { Id = "Tools", Name = "TOOLS" }, { Id = "Owned", Name = "OWNED" } }, function(id)
	view = id
	refresh()
end)
tabs.Select("Shop")
feedback = UIKit.Label(content, "Feedback", "", 22, Colors.Gold)
feedback.TextXAlignment = Enum.TextXAlignment.Center
grid, gridLayout = UIKit.Scroll(content, "Grid", "Grid")
gridLayout.CellSize = UDim2.fromOffset(TILE, TILE + 30)
-- the Owned tab with nothing bought yet: an empty crate
empty = Instance.new("Frame")
empty.Name = "Empty"
empty.BackgroundTransparency = 1
empty.Visible = false
empty.Parent = content
emptyPicture = ShowcaseKit.Picture(empty, "Picture", "EmptyBox")
emptyText = UIKit.Label(empty, "Text", "Nothing yet", 34, Colors.Muted)
emptyText.TextXAlignment = Enum.TextXAlignment.Center

local function ask(call: () -> any, upgradeId: string)
	if busy then
		return
	end
	busy = true
	local ok, reply = pcall(call)
	busy = false
	messageUntil = os.clock() + MESSAGE_SECONDS
	if ok and type(reply) == "table" then
		feedback.Text = tostring(reply.message or "")
		feedback.TextColor3 = if reply.ok then Colors.Good else Colors.Error
		UIKit.PlaySound(if reply.ok then "BuyUpgrade" else "Invalid")
		-- the tile flashes (docs/GAME_DESIGN.md: "Buying flashes the card"; the station puffs: BuildMoments)
		local tile = reply.ok and tiles[upgradeId]
		if tile and tile.card.Parent then
			ShowcaseKit.SetCardPalette(tile.card, "Ice")
			task.delay(0.25, function()
				if tile.card.Parent then
					ShowcaseKit.SetCardPalette(tile.card, tile.palette)
				end
			end)
		end
	else
		feedback.Text = "The server didn't answer. Try again."
		feedback.TextColor3 = Colors.Error
	end
end

local function buy(upgradeId: string)
	ask(function()
		return remote:InvokeServer(upgradeId)
	end, upgradeId)
end

-- Hold another tool you own (the server checks and swaps it): a tier, or an exclusive tool's id.
local function equip(tier: number | string)
	ask(function()
		return equipRemote:InvokeServer(tier)
	end, if type(tier) == "string" then "Tools/" .. tier else "Tools/Tool" .. tier)
end

-- Where a tile's parts go: the big picture, the big number, the name, the button (compact on a short window).
function placeTile(tile)
	local icon = tile.icon
	if icon:IsA("ImageLabel") then
		icon.Position, icon.Size = UDim2.new(0.5, 0, 0, if compact then -4 else -6), UDim2.fromOffset(if compact then 74 else 104, if compact then 74 else 104)
	else
		icon.Position, icon.Size = UDim2.fromOffset(0, 6), UDim2.new(1, 0, 0, if compact then 58 else 80)
	end
	tile.effect.Position, tile.effect.Size = UDim2.fromOffset(8, if compact then 66 else 96), UDim2.new(1, -16, 0, if compact then 34 else 44)
	-- (on a phone the name wraps onto two lines at 13.5 px or more: "Flamethrower Turret upgrade 3" on one was 9 px)
	tile.name.Position, tile.name.Size = UDim2.fromOffset(8, if compact then 96 else 138), UDim2.new(1, -16, 0, if compact then 42 else 24)
	tile.name.TextWrapped = compact
	tile.nameLimit.MinTextSize = if compact then MIN_NAME else 1
	tile.button.Position, tile.button.Size = UDim2.new(0, 10, 1, if compact then -50 else -62), UDim2.new(1, -20, 0, if compact then 42 else 52)
end

-- A tile (key: its own name in the grid; the Tools tab keeps its own tiles, "Tools/Tool<n>").
local function tileFor(upgrade, key: string?)
	key = key or upgrade.Id
	local tile = tiles[key] -- (and its button's action: nil buys, "Equip" holds an owned tool)
	if tile then
		return tile
	end
	local look = KIND_LOOK[upgrade.Kind]
	local card = ShowcaseKit.Card(grid, key, look.Palette)
	local iconKey, badged = iconFor(upgrade)
	local image = UIKit.IconImage(iconKey)
	local icon
	if image then
		icon = Instance.new("ImageLabel")
		icon.Name = "Icon"
		icon.BackgroundTransparency = 1
		icon.Image = image
		icon.ScaleType = Enum.ScaleType.Fit
		icon.AnchorPoint = Vector2.new(0.5, 0)
		icon.Position, icon.Size = UDim2.new(0.5, 0, 0, -6), UDim2.fromOffset(104, 104)
		icon.Parent = card
		local badgeImage = badged and UIKit.IconImage("UpgradeBadge")
		if badgeImage then
			local badge = Instance.new("ImageLabel")
			badge.Name = "Badge"
			badge.BackgroundTransparency = 1
			badge.Image = badgeImage
			badge.ScaleType = Enum.ScaleType.Fit
			badge.AnchorPoint = Vector2.new(1, 1)
			badge.Position, badge.Size = UDim2.fromScale(1.08, 1.04), UDim2.fromScale(0.5, 0.5)
			badge.ZIndex = 6
			badge.Parent = icon
		end
	else
		icon = UIKit.Label(card, "Icon", look.Emoji, 64)
		icon.Position, icon.Size = UDim2.fromOffset(0, 8), UDim2.new(1, 0, 0, 80)
		icon.TextXAlignment = Enum.TextXAlignment.Center
	end
	-- the big number, then the name small
	local effect = UIKit.Label(card, "Effect", EconomyRules.Badge(upgrade), 44, Colors.Gold)
	effect.Position, effect.Size = UDim2.fromOffset(8, 96), UDim2.new(1, -16, 0, 44)
	effect.TextXAlignment = Enum.TextXAlignment.Center
	effect.TextScaled = true
	effect.Outline.Thickness = 5
	local effectLimit = Instance.new("UITextSizeConstraint")
	effectLimit.MaxTextSize = 44
	effectLimit.Parent = effect
	local name = UIKit.Label(card, "Name", upgrade.Name, 20, Colors.Muted, false)
	name.Position, name.Size = UDim2.fromOffset(8, 138), UDim2.new(1, -16, 0, 24)
	name.TextXAlignment = Enum.TextXAlignment.Center
	name.TextScaled = true
	name.TextTruncate = Enum.TextTruncate.None
	local nameLimit = Instance.new("UITextSizeConstraint")
	nameLimit.MaxTextSize = 20
	nameLimit.Parent = name
	local button = UIKit.Button(card, "BuyButton", "", "Buy", 22)
	button.Position, button.Size = UDim2.new(0, 10, 1, -62), UDim2.new(1, -20, 0, 52)
	for _, item in { icon, name, effect, button } do
		item.ZIndex = 5
	end
	button.Activated:Connect(function()
		if not button.Active then
			return
		end
		if tile.action == "Equip" then
			equip(if upgrade.Kind == "Exclusive" then upgrade.ExclusiveId else upgrade.Tier or 1)
		else
			buy(upgrade.Id)
		end
	end)
	tile = { card = card, button = button, palette = look.Palette, icon = icon, name = name, nameLimit = nameLimit, effect = effect, upgrade = upgrade }
	tiles[key] = tile
	placeTile(tile)
	return tile
end

-- The day each exclusive tool is won on (DailyConfig), for its locked button.
local DailyConfig = require(ReplicatedStorage.DailyConfig)
local WON_ON = {}
for day, entry in DailyConfig.Days do
	for _, reward in entry.Rewards do
		if reward.Kind == "ExclusiveTool" then
			WON_ON[reward.Id] = day
		end
	end
end

-- The Tools tab: the exclusive tools first, then every tool in order, owned, next, or a silhouette.
local function showTools(data)
	local exclusive = EconomyRules.HeldExclusive(data)
	local holding = if exclusive then nil else EconomyRules.ToolTier(data)
	local best = EconomyRules.BestToolTier(data)
	for order, info in UpgradeConfig.ExclusiveTools do
		local tile = tileFor({ Id = "Exclusive" .. info.Id, Kind = "Exclusive", Name = info.Name, Tier = info.Tier, Cost = 0, ExclusiveId = info.Id },
			"Tools/" .. info.Id)
		if not tile.sticker then
			tile.sticker = ShowcaseKit.Sticker(tile.card, "EXCLUSIVE", "Gift")
		end
		tile.card.Visible = true
		tile.card.LayoutOrder = -10 + order
		local owned = EconomyRules.OwnsExclusive(data, info.Id)
		tile.action = nil
		tile.effect.Text = `{NumberFormat.Short(UpgradeConfig.Tools[best].TapDamage)}/tap`
		tile.name.Text = if compact then info.Short or info.Name else info.Name -- (a phone's compact tile: the short name)
		if tile.icon:IsA("ImageLabel") then
			ShowcaseKit.SetSilhouette(tile.icon, not owned)
		end
		if exclusive and exclusive.Id == info.Id then
			UIKit.SetButton(tile.button, "EQUIPPED", "Gold", false)
			ShowcaseKit.SetCardPalette(tile.card, "Ice")
		elseif owned then
			tile.action = "Equip"
			UIKit.SetButton(tile.button, "EQUIP", "Go", true)
			ShowcaseKit.SetCardPalette(tile.card, tile.palette)
		else
			UIKit.SetButton(tile.button, `DAILY DAY {WON_ON[info.Id] or "?"}`, "Done", false)
			ShowcaseKit.SetCardPalette(tile.card, "Locked")
		end
	end
	for tier, info in UpgradeConfig.Tools do
		local upgrade = UpgradeConfig.Get("Tool" .. tier) or { Id = "Tool1", Kind = "Tool", Name = info.Name, Tier = 1, Cost = 0 }
		local tile = tileFor(upgrade, "Tools/Tool" .. tier)
		tile.card.Visible = true
		tile.card.LayoutOrder = tier
		local later = tier > best + 1
		tile.action = nil
		-- a later tool: its silhouette and its price only
		tile.name.Text = if later then "" else info.Name
		tile.effect.Text = if later then "" else EconomyRules.Badge(upgrade)
		if tile.icon:IsA("ImageLabel") then
			ShowcaseKit.SetSilhouette(tile.icon, later)
		else
			tile.icon.TextTransparency = if later then 0.6 else 0
		end
		if tier == holding then
			UIKit.SetButton(tile.button, "EQUIPPED", "Gold", false)
			ShowcaseKit.SetCardPalette(tile.card, "Ice") -- (the one in your hand stands out)
		elseif tier <= best then
			tile.action = "Equip"
			UIKit.SetButton(tile.button, "EQUIP", "Go", true)
			ShowcaseKit.SetCardPalette(tile.card, tile.palette)
		elseif tier == best + 1 then
			local unlocked, reason = EconomyRules.UpgradeUnlocked(data, upgrade.Id)
			local affordable = unlocked and data.Crystals >= upgrade.Cost
			local caption = if unlocked then "💎 " .. NumberFormat.Short(upgrade.Cost) else tostring(reason)
			UIKit.SetButton(tile.button, caption, if affordable then "Buy" else "Done", affordable)
			ShowcaseKit.SetCardPalette(tile.card, if affordable then tile.palette else "Locked")
		else
			UIKit.SetButton(tile.button, "💎 " .. NumberFormat.Short(upgrade.Cost), "Done", false)
			ShowcaseKit.SetCardPalette(tile.card, "Locked")
		end
	end
end

function refresh()
	local data = ClientState.Data()
	if not data or not window.IsOpen() then
		return
	end
	if os.clock() >= messageUntil then
		feedback.Text = `You have 💎 {NumberFormat.Short(data.Crystals)} crystals`
		feedback.TextColor3 = Colors.Gold
	end
	for _, tile in tiles do
		tile.card.Visible = false
	end
	empty.Visible = view == "Owned" and #data.Upgrades == 0
	if view == "Tools" then
		showTools(data)
		return
	end
	if view == "Owned" then
		for order, id in data.Upgrades do
			local upgrade = UpgradeConfig.Get(id)
			if upgrade then
				local tile = tileFor(upgrade)
				tile.card.Visible = true
				tile.card.LayoutOrder = order
				UIKit.SetButton(tile.button, "OWNED", "Gold", false)
				ShowcaseKit.SetCardPalette(tile.card, tile.palette)
			end
		end
		return
	end
	for order, entry in EconomyRules.UpgradeList(data) do
		local upgrade = entry.Upgrade
		local tile = tileFor(upgrade)
		tile.card.Visible = true
		tile.card.LayoutOrder = order
		local affordable = entry.Unlocked and data.Crystals >= upgrade.Cost
		local caption = if entry.Unlocked then "💎 " .. NumberFormat.Short(upgrade.Cost) else tostring(entry.Reason)
		UIKit.SetButton(tile.button, caption, if affordable then "Buy" else "Done", affordable)
		-- dimmed until affordable
		ShowcaseKit.SetCardPalette(tile.card, if affordable then tile.palette else "Locked")
	end
end

ClientState.Changed(function()
	refresh()
end)
UIKit.MenuButton("Upgrades").Activated:Connect(function()
	window.Toggle()
	messageUntil = 0
	refresh()
end)
