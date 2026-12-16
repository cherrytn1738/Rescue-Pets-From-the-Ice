-- The Upgrades panel (docs/GAME_DESIGN.md, "Screens" and "Upgrades in detail"; its design
-- store-assets/visual-review/ui-redesign/upgrades/SPEC.md, in the panel shell): a grid of square
-- upgrade tiles sorted by price, dimmed until affordable, with an Owned tab. The list is the next tier
-- of each upgrade line (EconomyRules.UpgradeList); the server checks every unlock rule and price
-- (BuyUpgrade). Picture-first: each tile leads with a big icon (UITheme.Icons, rendered from the game's models: the
-- tool, the building with an up-arrow badge, Frost Touch, the ice upgrades; without the picture, its kind's emoji) and a
-- big number (EconomyRules.Badge: "30/tap", "x2", "+10%", "-1 s"), its name small under it, and the price on its button.
-- A pill beside the tabs shows your crystals (the crystal and the amount); the answer to a purchase shows for a few
-- seconds in a pill at the bottom.
-- The Tools tab shows all 18 tools in order, each owned one with its tap damage big ("30/tap"): the one in your hand
-- says Equipped, every other one you own this run has an Equip button (the EquipTool remote: the server checks you own
-- it and swaps the tool in your hand); then the next one (its price, or the block level it waits for, and a buy button),
-- and dark silhouettes of the later ones with their price. The Owned tab shows an empty crate ("Nothing yet") until something is bought this run.
-- The Tools tab starts with the Exclusive section: the daily calendar's exclusive tools (UpgradeConfig.ExclusiveTools),
-- each with an EXCLUSIVE sticker, the damage it hits with (the best tool owned: "= your best"), and Equip once won
-- (EquipTool with its id), Equipped while held, or "Daily Day 6/7" until won.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EconomyRules = require(ReplicatedStorage.EconomyRules)
local NumberFormat = require(ReplicatedStorage.NumberFormat)
local ShowcaseKit = require(ReplicatedStorage.ShowcaseKit)
local UIKit = require(ReplicatedStorage.UIKit)
local UITheme = require(ReplicatedStorage.UITheme)
local UpgradeConfig = require(ReplicatedStorage.UpgradeConfig)
local ClientState = require(script.Parent.ClientState)

local remote = ReplicatedStorage:WaitForChild("BuyUpgrade") :: RemoteFunction
local equipRemote = ReplicatedStorage:WaitForChild("EquipTool") :: RemoteFunction
local Colors = UIKit.Colors
local TextService = game:GetService("TextService")

local TILE = 196
local TILE_HEIGHT = TILE + 40 -- (the name has two lines' room: "Swinging counterweight and pulleys")
local COMPACT_HEIGHT = 202 -- a compact tile: its name has three lines' room at 13.5 px on the narrowest phone
local MIN_TILE = 160 -- a compact tile at least this wide (its price button and wrapped name still read)
local LIP = 6 -- (each tile's cell holds the card and its hard lip under it: ShowcaseKit.CardCell)
local SHORT = 420 -- a window shorter than this (a landscape phone): compact tiles, so a whole row shows with its buttons
-- A tile's name never smaller than this, in screen pixels (a UITextSizeConstraint's sizes are pixels, not menu units)
local MIN_NAME_PX = 13 -- (a whole number: Roblox rounds MinTextSize down)
local KIND_LOOK = {
	Tool = { Emoji = "⛏️", Palette = "Teal" },
	FrostTouch = { Emoji = "❄️", Palette = "Aurora" },
	Building = { Emoji = "🏗️", Palette = "Orange" },
	Ice = { Emoji = "💎", Palette = "Purple" },
	Exclusive = { Emoji = "⚔️", Palette = "Aurora" }, -- (the daily calendar's tools)
}

local MESSAGE_SECONDS = 3
local messageToken = 0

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
local tabs, grid, gridLayout, feedback, setFeedback, crystals, setCrystals, empty, emptyPicture, emptyText
local compact = false
local placeTile
local tiles = {}
local busy = false

-- The room the crystals pill takes beside the tabs (sized for the longest amount, "888.8Qa").
local function crystalsRoom(): number
	local size = crystals.Text.TextSize
	return TextService:GetTextSize("888.8Qa", size, crystals.Text.Font, Vector2.new(1e6, 1e6)).X + crystals.Size.Y.Offset + 48 -- (its picture, padding and gap)
end

local window = ShowcaseKit.Window("UpgradesWindow", "Upgrades", {
	look = "Panel",
	cornerIcon = UIKit.IconImage("Upgrades"),
	width = 940,
	height = 640,
	onLayout = function(width, height)
		-- the tabs share the row with the crystals pill on its right
		local room = crystalsRoom()
		tabs.frame.Position, tabs.frame.Size = UDim2.fromOffset(0, 0), UDim2.fromOffset(width - room, 56)
		local tabWidth = math.min(170, math.floor((width - room - 8 - 8 * 2) / 3))
		for _, button in tabs.buttons do
			button.Size = UDim2.new(0, tabWidth, 1, -8)
		end
		crystals.Position = UDim2.fromOffset(width - 2, 28)
		grid.Position, grid.Size = UDim2.fromOffset(0, 64), UDim2.fromOffset(width, height - 68)
		feedback.Position = UDim2.fromOffset(width / 2, height - feedback.Size.Y.Offset / 2 - 10)
		-- the empty crate fits the grid's room
		local emptyRoom = height - 80
		local picture = math.clamp(emptyRoom - 56, 60, 170)
		empty.Position, empty.Size = UDim2.fromOffset(0, 70), UDim2.fromOffset(width, emptyRoom)
		emptyPicture.Position, emptyPicture.Size = UDim2.new(0.5, 0, 0, picture / 2 + 2), UDim2.fromOffset(picture, picture)
		emptyText.Position, emptyText.Size = UDim2.fromOffset(0, picture + 6), UDim2.new(1, 0, 0, 40)
		local short = height < SHORT
		-- a compact tile shares the row's width: as many as fit at TILE, or four when each stays MIN_TILE or wider (a
		-- whole row of four on an 844x390 phone)
		local tileWidth = TILE
		if short then
			local pad = gridLayout.CellPadding.X.Offset
			local usable = width - 34 -- (the list's padding, 10 + 16, and its scroll bar)
			local columns = math.max(1, math.floor((usable + pad) / (TILE + pad)), math.min(4, math.floor((usable + pad) / (MIN_TILE + pad))))
			tileWidth = math.min(TILE, math.floor((usable - pad * (columns - 1)) / columns))
		end
		gridLayout.CellSize = UDim2.fromOffset(tileWidth, (if short then COMPACT_HEIGHT else TILE_HEIGHT) + LIP)
		if short ~= compact then
			compact = short
			for _, tile in tiles do
				placeTile(tile)
			end
		end
	end,
})
local content = window.content

local refresh
tabs = UIKit.Tabs(content, { { Id = "Shop", Name = "Upgrades" }, { Id = "Tools", Name = "Tools" }, { Id = "Owned", Name = "Owned" } }, function(id)
	view = id
	refresh()
end)
tabs.Select("Shop")
-- your crystals: a blue pill with the crystal beside the tabs; a purchase's answer: a pill at the bottom for a moment
crystals, setCrystals = ShowcaseKit.Pill(content, "Crystals", 20, "Crystal")
crystals.AnchorPoint = Vector2.new(1, 0.5)
feedback, setFeedback = ShowcaseKit.Pill(content, "Feedback", 20)
feedback.AnchorPoint = Vector2.new(0.5, 0.5)
feedback.ZIndex = 15
grid, gridLayout = UIKit.Scroll(content, "Grid", "Grid")
ShowcaseKit.OpenList(grid)
gridLayout.CellSize = UDim2.fromOffset(TILE, TILE_HEIGHT + LIP)
-- the Owned tab with nothing bought yet: an empty crate
empty = Instance.new("Frame")
empty.Name = "Empty"
empty.BackgroundTransparency = 1
empty.Visible = false
empty.Parent = content
emptyPicture = ShowcaseKit.Picture(empty, "Picture", "EmptyBox")
emptyText = UIKit.Label(empty, "Text", "Nothing yet", 34, UITheme.Panel.Colours.Subtitle)
emptyText.TextXAlignment = Enum.TextXAlignment.Center

local function ask(call: () -> any, upgradeId: string)
	if busy then
		return
	end
	busy = true
	local ok, reply = pcall(call)
	busy = false
	messageToken += 1
	local token = messageToken
	task.delay(MESSAGE_SECONDS, function()
		if messageToken == token then
			setFeedback(nil)
		end
	end)
	if ok and type(reply) == "table" then
		setFeedback(tostring(reply.message or ""), if reply.ok then "Green" else "Red")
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
		setFeedback("The server didn't answer. Try again.", "Red")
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
	-- (the name wraps, at 13 px or more: a long one, "Swinging counterweight and pulleys", takes three lines on a
	-- phone and two on a PC)
	tile.name.Position, tile.name.Size = UDim2.fromOffset(8, if compact then 96 else 138), UDim2.new(1, -16, 0, if compact then 56 else 34)
	tile.name.TextWrapped = true
	tile.nameLimit.MinTextSize = MIN_NAME_PX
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
	local cell, card = ShowcaseKit.CardCell(grid, key, look.Palette)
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
	tile = { cell = cell, card = card, button = button, palette = look.Palette, icon = icon, name = name, nameLimit = nameLimit, effect = effect, upgrade = upgrade }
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
		tile.cell.Visible = true
		tile.cell.LayoutOrder = -10 + order
		local owned = EconomyRules.OwnsExclusive(data, info.Id)
		tile.action = nil
		tile.effect.Text = `{NumberFormat.Short(UpgradeConfig.Tools[best].TapDamage)}/tap`
		tile.name.Text = if compact then info.Short or info.Name else info.Name -- (a phone's compact tile: the short name)
		if tile.icon:IsA("ImageLabel") then
			ShowcaseKit.SetSilhouette(tile.icon, not owned)
		end
		if exclusive and exclusive.Id == info.Id then
			UIKit.SetButton(tile.button, "Equipped", "Gold", false)
			ShowcaseKit.SetCardPalette(tile.card, "Ice")
		elseif owned then
			tile.action = "Equip"
			UIKit.SetButton(tile.button, "Equip", "Go", true)
			ShowcaseKit.SetCardPalette(tile.card, tile.palette)
		else
			UIKit.SetButton(tile.button, `Daily Day {WON_ON[info.Id] or "?"}`, "Done", false)
			ShowcaseKit.SetCardPalette(tile.card, "Locked")
		end
	end
	for tier, info in UpgradeConfig.Tools do
		local upgrade = UpgradeConfig.Get("Tool" .. tier) or { Id = "Tool1", Kind = "Tool", Name = info.Name, Tier = 1, Cost = 0 }
		local tile = tileFor(upgrade, "Tools/Tool" .. tier)
		tile.cell.Visible = true
		tile.cell.LayoutOrder = tier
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
			UIKit.SetButton(tile.button, "Equipped", "Gold", false)
			ShowcaseKit.SetCardPalette(tile.card, "Ice") -- (the one in your hand stands out)
		elseif tier <= best then
			tile.action = "Equip"
			UIKit.SetButton(tile.button, "Equip", "Go", true)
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
	setCrystals(NumberFormat.Short(data.Crystals), "Blue")
	for _, tile in tiles do
		tile.cell.Visible = false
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
				tile.cell.Visible = true
				tile.cell.LayoutOrder = order
				UIKit.SetButton(tile.button, "Owned", "Gold", false)
				ShowcaseKit.SetCardPalette(tile.card, tile.palette)
			end
		end
		return
	end
	for order, entry in EconomyRules.UpgradeList(data) do
		local upgrade = entry.Upgrade
		local tile = tileFor(upgrade)
		tile.cell.Visible = true
		tile.cell.LayoutOrder = order
		local affordable = entry.Unlocked and data.Crystals >= upgrade.Cost
		-- a building upgrade's lock shows only the count ("Own 50"): the card already names the building,
		-- and the full reason ("Own 50 Flamethrower Turret") drew under 13 px on phones
		local reason = tostring(entry.Reason)
		local locked = if upgrade.Kind == "Building" and string.sub(reason, 1, 4) == "Own "
			then `Own {upgrade.UnlockAtOwned}`
			else reason
		local caption = if entry.Unlocked then "💎 " .. NumberFormat.Short(upgrade.Cost) else locked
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
	messageToken += 1
	setFeedback(nil)
	refresh()
end)
