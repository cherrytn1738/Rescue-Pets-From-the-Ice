-- The HUD (docs/GAME_DESIGN.md, "UI and controls"; its look: store-assets/visual-review/ui-redesign/hud/SPEC.md, sizes in
-- UITheme.Hud, px at 1920x1080 under one UIScale per element, UIKit.HudPx): the crystal counter and the menu tiles at the
-- left, the friend boost at the bottom left, the big PLOT tile at the bottom middle, the round settings button and luck
-- readout at the top right, your ice block's bar at the top centre (BlockBar), the Rhythm Streak's meter hanging under
-- it while a streak runs (StreakMeter), and a row of chips under them (Chips: the Ice Comet's, IceComet.client; boosts
-- running).
--
--   Menu (left edge): a tight grid of big square tiles, two to a row (Build, Upgrades, Pets, Book, Rebirth, Shop, Codes,
--     Advent, Daily, Invite: ShowcaseKit.HudButton). Each window finds its button by name (UIKit.MenuButton("Shop")
--     finds "ShopButton") and opens itself. On touch screens (and Studio's pretend phone screen, StudioScreenSize) the
--     menu sits at the top left, clear of the thumbstick and the jump button. When a rebirth is ready, a red "!" alert
--     bobs on REBIRTH's corner; from CreatureConfig.Pets.WarnAt pets one bobs on PETS (amber; red once over the
--     inventory size), and a gold one while five copies of a pet could become Golden (PetRules.GoldenReady; the
--     inventory warning comes first). BOOK shows its % along its top edge (BookMoment.client).
--   Crystal counter (top left on PC, above the menu; beside the menu on touch screens, above the thumbstick): a big
--     crystal, the amount, "+N/s" under it, counting smoothly toward the server's display copies (the Crystals and
--     CrystalsPerSecond attributes), the crystal and the amount pulsing a little as crystals come in (UITheme.Hud.Counter
--     Pulse: the hits' numbers show their damage to the ice, so this is where earning shows). Hidden while a window is open.
--   Friend boost (bottom left; beside the counter on touch screens): the friends' crystal boost, "+0%" when none, and a
--     green "+" that opens Roblox's invite prompt.
--   Block bar (top centre, under Roblox's top bar): only while you're in your own plot. "Too many pets!" (a red pill)
--     sits just under it while there are more pets than the inventory holds.
--   The final blow (docs/GAME_DESIGN.md "The rescue"): while your block waits on its last sliver for your own hit (the
--     plot's AwaitTap: the buildings brought it there), a big "TAP!" bounces over it ("CLICK!" with a mouse, the A
--     button's picture with a gamepad), the bar shows it over the HP, and a soft cue plays once. Never over the bar, its
--     chips or PLOT; hidden while a reveal plays or a window is open.
--   Gamepad: D-pad left selects the first button; from there the D-pad reaches every button (UIKit's selection rim).
-- Everything shown is a display copy the server publishes as attributes, never a value the client decides.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Audio = require(ReplicatedStorage.Audio)
local CreatureConfig = require(ReplicatedStorage.CreatureConfig)
local LayerConfig = require(ReplicatedStorage.LayerConfig)
local MapConfig = require(ReplicatedStorage.MapConfig)
local NumberFormat = require(ReplicatedStorage.NumberFormat)
local PetRules = require(ReplicatedStorage.PetRules)
local RebirthConfig = require(ReplicatedStorage.RebirthConfig)
local ShopAlertRules = require(ReplicatedStorage.ShopAlertRules)
local ShowcaseKit = require(ReplicatedStorage.ShowcaseKit)
local SocialRules = require(ReplicatedStorage.SocialRules)
local UIKit = require(ReplicatedStorage.UIKit)
local Banners = require(script.Parent:WaitForChild("Banners"))
local BlockBar = require(script.Parent:WaitForChild("BlockBar"))
local ClientState = require(script.Parent:WaitForChild("ClientState"))
local Effects = require(script.Parent:WaitForChild("Effects"))
local IceBlocks = require(script.Parent:WaitForChild("IceBlocks"))
local Juice = require(script.Parent:WaitForChild("Juice"))
local StreakMeter = require(script.Parent:WaitForChild("StreakMeter"))

local H = UIKit.Theme.Hud
local BUTTON = H.Tile.Size -- the grid's squares (px at 1080p)
local GAP = H.Tile.Gap
local TOP_ROOM = H.Grid.AlertRoom -- the top row's alerts and the BOOK % poke above the grid
local BOTTOM_ROOM = H.Tile.Lip -- the bottom row's lips hang below it
local COLUMNS = 2
local COUNTER = Vector2.new(H.Counter.Width, H.Counter.Height)
local ROUND = H.Round.Size
-- Each button: its name (the window looks for <Name>Button), its picture (a UITheme.Icons key; the
-- word alone until the icon is uploaded), its label (Title Case), its card palette and its place in the grid
-- (ADVENT, 8, is added by AdventWindow.client).
local MENU = {
	{ Name = "Build", Icon = "Build", Text = "Build", Palette = "Orange", Order = 1 },
	{ Name = "Upgrades", Icon = "Upgrades", Text = "Upgrades", Palette = "Green", Order = 2 },
	{ Name = "Pets", Icon = "Pets", Text = "Pets", Palette = "Pink", Order = 3 },
	{ Name = "Book", Icon = "Book", Text = "Book", Palette = "Teal", Order = 4 },
	{ Name = "Rebirth", Icon = "Rebirth", Text = "Rebirth", Palette = "Purple", Order = 5 },
	{ Name = "Shop", Icon = "Shop", Text = "Shop", Palette = "Glacier", Order = 6 },
	{ Name = "Codes", Icon = "Codes", Text = "Codes", Palette = "Blue", Order = 7 },
	{ Name = "Daily", Icon = "Daily", Text = "Daily", Palette = "Gold", Order = 9 }, -- (the 7-day calendar: DailyWindow.client, its "!")
	-- (shown only while Roblox lets this player send invites: InviteButton.client)
	{ Name = "Invite", Icon = "Invite", Text = "Invite", Palette = "Crimson", Order = 10, Hidden = true },
}
local Icons = UIKit.Theme.Icons
local localPlayer = Players.LocalPlayer

local _, root = UIKit.Screen("HUD", 5)

-- The menu ----------------------------------------------------------------------------------------

-- (the grid's height follows the buttons showing: other scripts add theirs (ADVENT) and hide some (INVITE))
local rows = math.ceil(#MENU / COLUMNS)
local gridWidth = BUTTON * COLUMNS + GAP * (COLUMNS - 1)
local gridHeight = BUTTON * rows + GAP * (rows - 1)

local menu = Instance.new("Frame")
menu.Name = "Menu"
menu.BackgroundTransparency = 1
menu.Size = UDim2.fromOffset(gridWidth, TOP_ROOM + gridHeight + BOTTOM_ROOM)
menu.Parent = root
local menuScale = Instance.new("UIScale")
menuScale.Parent = menu

local grid = Instance.new("Frame")
grid.Name = "Grid"
grid.BackgroundTransparency = 1
grid.Position = UDim2.fromOffset(0, TOP_ROOM)
grid.Size = UDim2.fromOffset(gridWidth, gridHeight)
grid.Parent = menu
local gridLayout = Instance.new("UIGridLayout")
gridLayout.CellSize = UDim2.fromOffset(BUTTON, BUTTON)
gridLayout.CellPadding = UDim2.fromOffset(GAP, GAP)
gridLayout.SortOrder = Enum.SortOrder.LayoutOrder
gridLayout.Parent = grid
for _, def in MENU do
	local button = ShowcaseKit.HudButton(grid, def.Name .. "Button", Icons[def.Icon], def.Text, def.Palette)
	button.LayoutOrder = def.Order
	button.Visible = not def.Hidden
end
local layoutMenu -- (set below: the HUD's layout)
local function refreshGrid()
	local shown = 0
	for _, child in grid:GetChildren() do
		if child:IsA("GuiButton") and child.Visible then
			shown += 1
		end
	end
	rows = math.max(1, math.ceil(shown / COLUMNS))
	gridHeight = BUTTON * rows + GAP * (rows - 1)
	grid.Size = UDim2.fromOffset(gridWidth, gridHeight)
	menu.Size = UDim2.fromOffset(gridWidth, TOP_ROOM + gridHeight + BOTTOM_ROOM)
	if layoutMenu then
		layoutMenu()
	end
end
local function watchButton(child: Instance)
	if child:IsA("GuiButton") then
		child:GetPropertyChangedSignal("Visible"):Connect(refreshGrid)
		refreshGrid()
	end
end
grid.ChildAdded:Connect(watchButton)
grid.ChildRemoved:Connect(refreshGrid)
for _, child in grid:GetChildren() do
	watchButton(child)
end

-- The alerts: a red "!" square on REBIRTH while a rebirth is ready; on PETS amber from CreatureConfig.Pets.WarnAt pets,
-- red past the inventory size, gold while a Golden combine is ready (ShowcaseKit.Alert; the conditions below).
local rebirthAlert = ShowcaseKit.Alert(grid:WaitForChild("RebirthButton"), "ReadyBubble", "Red")
local petsAlert = ShowcaseKit.Alert(grid:WaitForChild("PetsButton"), "FullBubble", "Amber")
-- whether any pet could become Golden now (worked out when the save changes, not every frame)
local goldenReady = false
ClientState.Changed(function(data)
	goldenReady = data ~= nil and data.Pets ~= nil and next(PetRules.GoldenReady(data.Pets)) ~= nil
end)
local petsAlertLook = nil

-- BUILD's and UPGRADES' "!": something new the crystals pay for that hasn't been seen in its window yet
-- (ShopAlertRules: a building not owned yet or an owned one's next station tier; an unlocked upgrade). Opening the
-- window clears it; it comes back only for something newer. None until the tutorial is done (it lights what to press).
local shopAlerts = {
	Build = { alert = ShowcaseKit.Alert(grid:WaitForChild("BuildButton"), "NewBubble", "Red"), window = "BuildWindow", seen = {}, keys = {} },
	Upgrades = { alert = ShowcaseKit.Alert(grid:WaitForChild("UpgradesButton"), "NewBubble", "Red"), window = "UpgradesWindow", seen = {}, keys = {} },
}
local function windowShown(name: string): boolean
	local gui = localPlayer.PlayerGui:FindFirstChild(name)
	return gui ~= nil and gui:IsA("ScreenGui") and gui.Enabled
end
-- REBIRTH's nudge (ShopAlertRules.StepNudge: the rebirth ready and no "!" on BUILD or UPGRADES): the tile's outline pulses
-- gold, the bonus a rebirth now would add shows on its top edge ("+1,670%"), and a soft chime plays once a run. Opening
-- Rebirth ends it for the run; a new "!" on BUILD or UPGRADES pauses it.
local N = H.Nudge
local rebirthTile = grid:WaitForChild("RebirthButton")
local rebirthStroke = rebirthTile:WaitForChild("Visual"):WaitForChild("UIStroke") :: UIStroke
local rebirthIcon = rebirthTile.Visual:WaitForChild("Icon") :: ImageLabel
local rebirthStrokeLook = { Color = rebirthStroke.Color, Thickness = rebirthStroke.Thickness }
local rebirthIconSize = rebirthIcon.Size
local nudgeState, nudgeShown = {}, false
local function showNudge(on: boolean, gain: number?)
	if on then
		local wave = 0.5 + 0.5 * math.sin(os.clock() * N.Speed)
		rebirthStroke.Color = rebirthStrokeLook.Color:Lerp(N.Glow, wave)
		rebirthStroke.Thickness = rebirthStrokeLook.Thickness + N.Grow * wave
		local grow = 1 + N.Icon * wave
		rebirthIcon.Size = UDim2.fromOffset(rebirthIconSize.X.Offset * grow, rebirthIconSize.Y.Offset * grow)
		ShowcaseKit.SetHudProgress(rebirthTile, if gain then ShopAlertRules.GainText(gain) else nil)
		local label = rebirthTile:FindFirstChild("Progress") :: TextLabel?
		if label then
			label.TextColor3 = N.Glow
		end
	elseif nudgeShown then
		rebirthStroke.Color, rebirthStroke.Thickness = rebirthStrokeLook.Color, rebirthStrokeLook.Thickness
		rebirthIcon.Size = rebirthIconSize
		ShowcaseKit.SetHudProgress(rebirthTile, nil)
	end
	nudgeShown = on
end

ClientState.Changed(function(data)
	for which, entry in shopAlerts do
		entry.keys = ShopAlertRules.Keys(data, which)
	end
end)

-- PLOT (bottom middle): one big tile with the igloo, on its own so it's easy to find and reach with a thumb. (Roblox's
-- backpack bar, which would sit there, is hidden: TapInput.client; the tool is given by script.) Built at a tile's size
-- and scaled up to H.Plot.Size.
local plotHolder = Instance.new("Frame")
plotHolder.Name = "PlotHolder"
plotHolder.BackgroundTransparency = 1
plotHolder.AnchorPoint = Vector2.new(0.5, 1)
plotHolder.Size = UDim2.fromOffset(BUTTON, BUTTON)
plotHolder.Parent = root
local plotScale = Instance.new("UIScale")
plotScale.Parent = plotHolder
local plotButton = ShowcaseKit.HudButton(plotHolder, "PlotButton", Icons.Home, "Plot", "Ice")
plotButton.Size = UDim2.fromScale(1, 1)

-- The crystal counter: a big crystal next to a huge outlined number, the rate under it -------------------------

local C = H.Counter
local counter = Instance.new("Frame")
counter.Name = "Counter"
counter.BackgroundTransparency = 1
counter.Size = UDim2.fromOffset(COUNTER.X, COUNTER.Y)
counter.Parent = root
local counterScale = Instance.new("UIScale")
counterScale.Parent = counter
local crystalIcon = ShowcaseKit.Picture(counter, "Icon", "Crystal")
crystalIcon.Position = UDim2.new(0, C.Icon / 2, 0.5, 0)
crystalIcon.Size = UDim2.fromOffset(C.Icon, C.Icon)
local crystalIconPulse = Instance.new("UIScale")
crystalIconPulse.Parent = crystalIcon
local crystalsLabel = UIKit.Label(counter, "Crystals", "0", ShowcaseKit.HudText(C.Number))
local crystalsPulse = Instance.new("UIScale")
crystalsPulse.Parent = crystalsLabel
crystalsLabel.Position = UDim2.fromOffset(C.NumberX, -6 + (C.NumberHeight - C.NumberBox) / 2)
crystalsLabel.Size = UDim2.new(1, -C.NumberX, 0, C.NumberBox)
crystalsLabel.TextTruncate = Enum.TextTruncate.None
crystalsLabel.Outline.Thickness, crystalsLabel.Outline.Color = C.NumberOutline, H.Outline
UIKit.Gradient(crystalsLabel, C.NumberFade[1], C.NumberFade[2])
local rateLabel = UIKit.Label(counter, "Rate", "+0/s", ShowcaseKit.HudText(C.Rate), C.RateColour)
rateLabel.Position, rateLabel.Size = UDim2.fromOffset(C.RateX, C.NumberHeight - 6), UDim2.new(1, -C.RateX, 0, COUNTER.Y - C.NumberHeight + 6)
rateLabel.TextTruncate = Enum.TextTruncate.None
rateLabel.Outline.Thickness, rateLabel.Outline.Color = C.RateOutline, H.Outline

-- The friend boost, a HUD line like the counter: the Friends icon, the boost ("+0%" when no friend is here, so it's
-- there to see) big and outlined over a small "Friend Boost", and a green "+" that opens Roblox's invite prompt
-- (InviteButton.client wires it and hides it while invites aren't allowed, like INVITE). Your Roblox friends in this
-- server give +10% crystals each (SocialService's FriendsHere attribute).
local F = H.Friends
local friendBoost = Instance.new("Frame")
friendBoost.Name = "FriendBoost"
friendBoost.BackgroundTransparency = 1
friendBoost.AutomaticSize = Enum.AutomaticSize.X
friendBoost.Size = UDim2.fromOffset(0, F.Height)
friendBoost.Parent = root
local friendScale = Instance.new("UIScale")
friendScale.Parent = friendBoost
local friendLayout = Instance.new("UIListLayout")
friendLayout.FillDirection = Enum.FillDirection.Horizontal
friendLayout.VerticalAlignment = Enum.VerticalAlignment.Center
friendLayout.SortOrder = Enum.SortOrder.LayoutOrder
friendLayout.Padding = UDim.new(0, F.Gap)
friendLayout.Parent = friendBoost
local friendIcon = ShowcaseKit.Picture(friendBoost, "Icon", "Friends")
friendIcon.AnchorPoint = Vector2.zero
friendIcon.Size = UDim2.fromOffset(F.Icon, F.Icon)
friendIcon.LayoutOrder = 1
local friendText = Instance.new("Frame")
friendText.Name = "Lines"
friendText.BackgroundTransparency = 1
friendText.AutomaticSize = Enum.AutomaticSize.X
friendText.Size = UDim2.fromOffset(0, F.Height)
friendText.LayoutOrder = 2
friendText.Parent = friendBoost
local friendLines = Instance.new("UIListLayout")
friendLines.VerticalAlignment = Enum.VerticalAlignment.Center
friendLines.SortOrder = Enum.SortOrder.LayoutOrder
friendLines.Padding = UDim.new(0, -6)
friendLines.Parent = friendText
local friendLabel = UIKit.Label(friendText, "Boost", "+0%", ShowcaseKit.HudText(F.Number), F.Idle)
friendLabel.AutomaticSize = Enum.AutomaticSize.X
friendLabel.Size = UDim2.fromOffset(0, F.NumberHeight)
friendLabel.TextTruncate = Enum.TextTruncate.None
friendLabel.Outline.Thickness, friendLabel.Outline.Color = F.NumberOutline, H.Outline
friendLabel.LayoutOrder = 1
local friendCaption = UIKit.Label(friendText, "Caption", "Friend Boost", ShowcaseKit.HudText(F.Caption), F.CaptionColour)
friendCaption.AutomaticSize = Enum.AutomaticSize.X
friendCaption.Size = UDim2.fromOffset(0, F.Height - F.NumberHeight + 6)
friendCaption.TextTruncate = Enum.TextTruncate.None
friendCaption.Outline.Thickness, friendCaption.Outline.Color = F.CaptionOutline, H.Outline
friendCaption.LayoutOrder = 2
local friendGap = Instance.new("Frame") -- (a little more room before the "+")
friendGap.Name = "Gap"
friendGap.BackgroundTransparency = 1
friendGap.Size = UDim2.fromOffset(F.PlusGap - F.Gap, 1)
friendGap.LayoutOrder = 3
friendGap.Parent = friendBoost
local invitePlus = ShowcaseKit.PlusButton(friendBoost, "InvitePlus")
invitePlus.LayoutOrder = 4
invitePlus.Visible = false -- (InviteButton.client shows it while this player can send invites)

-- "Too many pets!": a red pill just under the block bar while there are more pets than the inventory holds (the
-- PETS tile's red "!" says the same). A label, not a control.
local W = H.Warning
local petsWarning = Instance.new("Frame")
petsWarning.Name = "PetsWarning"
petsWarning.AnchorPoint = Vector2.new(0.5, 0)
petsWarning.AutomaticSize = Enum.AutomaticSize.X
petsWarning.Size = UDim2.fromOffset(0, W.Height)
petsWarning.BackgroundColor3 = Color3.new(1, 1, 1)
petsWarning.Visible = false
petsWarning.Parent = root
UIKit.Corner(petsWarning, W.Height / 2)
UIKit.Stroke(petsWarning, H.Outline, W.Outline)
UIKit.Gradient(petsWarning, W.Fill[1], W.Fill[2])
local warningScale = Instance.new("UIScale")
warningScale.Parent = petsWarning
local warningPadding = Instance.new("UIPadding")
warningPadding.PaddingLeft, warningPadding.PaddingRight = UDim.new(0, 6), UDim.new(0, 22)
warningPadding.Parent = petsWarning
local warningLayout = Instance.new("UIListLayout")
warningLayout.FillDirection = Enum.FillDirection.Horizontal
warningLayout.VerticalAlignment = Enum.VerticalAlignment.Center
warningLayout.SortOrder = Enum.SortOrder.LayoutOrder
warningLayout.Padding = UDim.new(0, W.Gap)
warningLayout.Parent = petsWarning
local warningIcon = ShowcaseKit.Picture(petsWarning, "Icon", "Pets")
warningIcon.AnchorPoint = Vector2.zero
warningIcon.Size = UDim2.fromOffset(W.Icon, W.Icon)
warningIcon.LayoutOrder = 1
local warningText = UIKit.Label(petsWarning, "Text", "Too many pets!", ShowcaseKit.HudText(W.Text))
warningText.AutomaticSize = Enum.AutomaticSize.X
warningText.Size = UDim2.fromOffset(0, W.Height - 8)
warningText.TextTruncate = Enum.TextTruncate.None
warningText.Outline.Thickness, warningText.Outline.Color = W.Outline, H.Outline
warningText.LayoutOrder = 2

-- The block bar (top centre) and the chips under it -----------------------------------------------------

local bar = BlockBar.new(root)
bar.frame.Position = UDim2.new(0.5, 0, 0, 6)
local TapFeedback = require(script.Parent:WaitForChild("TapFeedback"))
TapFeedback.Tapped:Connect(function()
	bar:Hit(Effects.Reduced(), if Juice.Enabled() then Juice.Heat() else nil)
end)

-- the Rhythm Streak's meter, hanging just under the bar while a streak runs (StreakMeter); what comes under the bar
-- makes room for it smoothly (streakRoom), so nothing jumps when a streak starts or breaks
local streakMeter = StreakMeter.new(root)
local streakRoom, streakTop = 0, 0

local chips = Instance.new("Frame")
chips.Name = "Chips"
chips.BackgroundTransparency = 1
chips.AnchorPoint = Vector2.new(0.5, 0)
chips.Size = UDim2.fromOffset(1100, H.Chip.Height)
chips.Parent = root
local chipsScale = Instance.new("UIScale")
chipsScale.Parent = chips
local chipsLayout = Instance.new("UIListLayout")
chipsLayout.FillDirection = Enum.FillDirection.Horizontal
chipsLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
chipsLayout.SortOrder = Enum.SortOrder.LayoutOrder
chipsLayout.Padding = UDim.new(0, H.Chip.Gap)
chipsLayout.Parent = chips
-- the boosts running: Comet Power (shown here only while the block bar isn't: the bar wears it) and the Server Frost Rush
local cometPowerChip, setCometPowerChip = ShowcaseKit.Chip(chips, "CometPowerChip", "IceComet", "", Color3.fromRGB(255, 220, 110))
cometPowerChip.LayoutOrder = 2
cometPowerChip.Visible = false
cometPowerChip.Active = false
cometPowerChip.Selectable = false -- (a label, not a control: the gamepad skips it)
local serverRushChip, setServerRushChip = ShowcaseKit.Chip(chips, "ServerRushChip", "Crystal", "", Color3.fromRGB(150, 230, 255))
serverRushChip.LayoutOrder = 3
serverRushChip.Visible = false
serverRushChip.Active = false
serverRushChip.Selectable = false -- (a label, not a control: the gamepad skips it)
-- luck running out: your Luck Potion and the server's Server Luck (LuckService)
local potionChip, setPotionChip = ShowcaseKit.Chip(chips, "LuckPotionChip", "LuckPotion", "", Color3.fromRGB(140, 250, 150))
potionChip.LayoutOrder = 4
potionChip.Visible = false
potionChip.Active = false
potionChip.Selectable = false -- (a label, not a control: the gamepad skips it)
local serverLuckChip, setServerLuckChip = ShowcaseKit.Chip(chips, "ServerLuckChip", "Luck", "", Color3.fromRGB(140, 250, 150))
serverLuckChip.LayoutOrder = 5
serverLuckChip.Visible = false
serverLuckChip.Active = false
serverLuckChip.Selectable = false -- (a label, not a control: the gamepad skips it)
-- the head start after a rebirth (RebirthConfig.HeadStart, the player attribute HeadStartTo): the ice already beaten
-- flies by up to that level
local HEAD_START_COLOUR = Color3.fromRGB(255, 190, 90)
local headStartChip, setHeadStartChip = ShowcaseKit.Chip(chips, "HeadStartChip", "Rebirth", "", HEAD_START_COLOUR)
headStartChip.LayoutOrder = 1
headStartChip.Visible = false
headStartChip.Active = false
headStartChip.Selectable = false -- (a label, not a control: the gamepad skips it)
-- its banners: "HEAD START!" when one begins (a rebirth), "NEW GROUND!" when the player is past it
local lastHeadStartTo = localPlayer:GetAttribute("HeadStartTo")
localPlayer:GetAttributeChangedSignal("HeadStartTo"):Connect(function()
	local headStartTo = localPlayer:GetAttribute("HeadStartTo")
	if type(headStartTo) == "number" and lastHeadStartTo == nil then
		Banners.Big("HEAD START!", `Ice you've beaten flies by, up to level {headStartTo}`, HEAD_START_COLOUR, 3, nil,
			{ Small = true, WaitForWindows = true, ToastText = `Head start: ice you've beaten flies by, up to level {headStartTo}` })
	elseif headStartTo == nil and type(lastHeadStartTo) == "number" and (localPlayer:GetAttribute("BlockLevel") or 0) == lastHeadStartTo then
		Banners.Big("NEW GROUND!", `Level {lastHeadStartTo}: ice you've never broken`, Color3.fromRGB(150, 230, 255), 2.6, nil,
			{ Small = true, WaitForWindows = true, ToastText = `New ground: level {lastHeadStartTo}` })
	end
	lastHeadStartTo = headStartTo
end)

-- The final blow's prompt: over your block while it waits for your own hit
local TAP_COLOUR = Color3.fromRGB(255, 244, 170)
local tapPrompt = Instance.new("Frame")
tapPrompt.Name = "TapPrompt"
tapPrompt.BackgroundTransparency = 1
tapPrompt.AnchorPoint = Vector2.new(0.5, 1)
tapPrompt.Visible = false
tapPrompt.ZIndex = 20
tapPrompt.Parent = root
local tapPromptScale = Instance.new("UIScale")
tapPromptScale.Parent = tapPrompt
local tapWordLabel = UIKit.Label(tapPrompt, "Word", "TAP!", 48, TAP_COLOUR)
tapWordLabel.AnchorPoint = Vector2.new(0.5, 0.5)
tapWordLabel.Position = UDim2.fromScale(0.5, 0.5)
tapWordLabel.Size = UDim2.fromScale(1, 1)
tapWordLabel.TextXAlignment = Enum.TextXAlignment.Center
tapWordLabel.TextTruncate = Enum.TextTruncate.None
tapWordLabel.ZIndex = 21
local tapIcon = Instance.new("ImageLabel")
tapIcon.Name = "Button"
tapIcon.BackgroundTransparency = 1
tapIcon.AnchorPoint = Vector2.new(0.5, 0.5)
tapIcon.Position = UDim2.fromScale(0.5, 0.5)
tapIcon.Size = UDim2.fromScale(1, 1)
tapIcon.SizeConstraint = Enum.SizeConstraint.RelativeYY
tapIcon.ScaleType = Enum.ScaleType.Fit
tapIcon.ZIndex = 21
tapIcon.Visible = false
tapIcon.Parent = tapPrompt
local readyFor = nil -- the held block the ready cue played for (once per block)

-- What a hit is called on this device: "TAP!" on touch, "CLICK!" with a mouse; with a gamepad, the A button's picture.
local function tapWord(): (string, string?)
	if UIKit.UsingGamepad() then
		local ok, image = pcall(UserInputService.GetImageForKeyCode, UserInputService, Enum.KeyCode.ButtonA)
		return "TAP!", if ok and type(image) == "string" and image ~= "" then image else nil
	end
	return if UIKit.TouchLayout() then "TAP!" else "CLICK!", nil
end

-- The bottom of the HUD's top band as shown (the block's bar, the streak meter, "Too many pets!" and the chips), in
-- screen pixels under the top bar: the TAP! prompt and the hits' damage numbers (TapFeedback) stay below it.
local function topBandBottom(): number?
	local bottom = nil
	local function add(frame: GuiObject)
		if frame.Visible then
			bottom = math.max(bottom or -math.huge, frame.AbsolutePosition.Y + frame.AbsoluteSize.Y)
		end
	end
	add(bar.frame)
	add(streakMeter.frame)
	add(petsWarning)
	for _, chip in chips:GetChildren() do
		if chip:IsA("GuiObject") then
			add(chip)
		end
	end
	return bottom
end
TapFeedback.SetHudFloor(topBandBottom)

-- The prompt just above your block's top, never over the bar and its chips (above) or PLOT (below)
local function placeTapPrompt(view, word: string, image: string?)
	local camera = Workspace.CurrentCamera
	local block = view and view.block
	if not camera or not block then
		return false
	end
	local point = camera:WorldToViewportPoint(block.Position + Vector3.new(0, block.Size.Y / 2, 0))
	if point.Z <= 0 then
		return false
	end
	local height = math.floor(math.clamp(UIKit.ScreenSize().Y * 0.1, 36, 72))
	local width = height * 3.4
	tapPrompt.Size = UDim2.fromOffset(width, height)
	tapWordLabel.Text = word
	tapWordLabel.TextSize = math.floor(height * 0.82)
	tapWordLabel.Visible = image == nil
	tapIcon.Visible = image ~= nil
	tapIcon.Image = image or ""
	local origin = root.AbsolutePosition
	local area = root.AbsoluteSize
	local bounce = math.abs(math.sin(os.clock() * 5))
	local top = math.max(bar.frame.AbsolutePosition.Y + bar.frame.AbsoluteSize.Y, topBandBottom() or -math.huge)
	top = top - origin.Y + 10 + height * 1.12 -- (its bottom edge: room for the whole prompt, bounced, under the bar)
	local bottom = plotHolder.AbsolutePosition.Y - origin.Y - 10
	local y = point.Y - GuiService:GetGuiInset().Y - origin.Y - 8 -- (the HUD starts under Roblox's top bar)
	y = math.clamp(y, top, math.max(top, bottom))
	local x = math.clamp(point.X - origin.X, width / 2 + 8, area.X - width / 2 - 8)
	-- never over the friend boost line (beside the counter on touch screens): lifted above it, else not shown (the bar
	-- says TAP! over the HP; beside the line it would cover the counter or the right-hand column)
	local friendLeft = friendBoost.AbsolutePosition.X - origin.X
	local friendTop = friendBoost.AbsolutePosition.Y - origin.Y
	local friendRight = friendLeft + friendBoost.AbsoluteSize.X
	local friendBottom = friendTop + friendBoost.AbsoluteSize.Y
	if friendBoost.Visible and y - height * 1.12 < friendBottom and y > friendTop
		and x + width / 2 > friendLeft and x - width / 2 < friendRight then
		if friendTop - 4 >= top then
			y = friendTop - 4
		else
			return false
		end
	end
	tapPrompt.Position = UDim2.fromOffset(x, y - bounce * height * 0.12)
	tapPromptScale.Scale = 1 + 0.08 * bounce
	return true
end

-- The settings button, top right: a small round dark button with the gear (SettingsWindow.client finds it by name).
local gear = ShowcaseKit.RoundButton(root, "SettingsButton", "Settings")
gear.AnchorPoint = Vector2.new(1, 0)
local gearScale = Instance.new("UIScale")
gearScale.Parent = gear

-- The luck readout (docs/GAME_DESIGN.md "Luck"), under the settings button: a round dark button with the clover and
-- "x2.5" on its bottom edge, the player's luck as the server works it out (the Luck attribute: LuckService). It opens
-- the Luck panel (LuckWindow.client finds it by name).
local luckHolder = Instance.new("Frame")
luckHolder.Name = "LuckHolder"
luckHolder.BackgroundTransparency = 1
luckHolder.AnchorPoint = Vector2.new(1, 0)
luckHolder.Size = UDim2.fromOffset(ROUND, ROUND)
luckHolder.Parent = root
local luckScale = Instance.new("UIScale")
luckScale.Parent = luckHolder

-- Touch screens: DAILY and INVITE move out of the menu into a column on the right, under the luck readout (a phone
-- has room for four rows of menu tiles, and a fifth would run off the bottom). Same buttons, same names.
local SIDE_BUTTONS = { "DailyButton", "InviteButton" }
local side = Instance.new("Frame")
side.Name = "SideColumn"
side.BackgroundTransparency = 1
side.AnchorPoint = Vector2.new(1, 0)
side.Size = UDim2.fromOffset(BUTTON, BUTTON * 2 + GAP + BOTTOM_ROOM)
side.Parent = root
local sideScale = Instance.new("UIScale")
sideScale.Parent = side
local sideList = Instance.new("UIListLayout")
sideList.Padding = UDim.new(0, GAP + BOTTOM_ROOM)
sideList.SortOrder = Enum.SortOrder.LayoutOrder
sideList.HorizontalAlignment = Enum.HorizontalAlignment.Right
sideList.Parent = side
local sideWanted = false -- (the column shows on touch screens only)
local function placeSideButtons(touch: boolean)
	for _, name in SIDE_BUTTONS do
		local button = grid:FindFirstChild(name) or side:FindFirstChild(name)
		local wanted = if touch then side else grid
		if button and button.Parent ~= wanted then
			button.Size = UDim2.fromOffset(BUTTON, BUTTON) -- (the grid sizes its own cells; the column needs a size)
			button.Parent = wanted
		end
	end
end
local luckButton = ShowcaseKit.RoundButton(luckHolder, "LuckButton", "Luck", H.Round.LuckIcon)
luckButton.Size = UDim2.fromScale(1, 1)
local luckIcon = luckButton.Visual:FindFirstChild("Icon") :: ImageLabel
luckIcon.Position = UDim2.new(0.5, 0, 0.5, -4)
local luckCaption: TextLabel? = UIKit.Label(luckButton.Visual, "Value", "x1", ShowcaseKit.HudText(H.Round.LuckText), H.Round.LuckColour)
do
	local value = luckCaption :: TextLabel
	value.AnchorPoint = Vector2.new(0.5, 0.5)
	value.Position = UDim2.new(0.5, 0, 1, -6)
	value.Size = UDim2.fromOffset(ROUND + 24, 32)
	value.TextXAlignment = Enum.TextXAlignment.Center
	value.TextTruncate = Enum.TextTruncate.None
	value.Outline.Thickness, value.Outline.Color = H.Round.LuckOutline, H.Outline
	value.ZIndex = luckButton.Visual.ZIndex + 5
end
local function luckText(): string
	local luck = localPlayer:GetAttribute("Luck")
	luck = if type(luck) == "number" then luck else 1
	return "x" .. string.gsub(string.format("%.2f", luck), "%.?0+$", "")
end

-- Is your character in your own plot (as the server counts it: PlotService.InOwnPlot)?
local function inOwnPlot(index: number?): boolean
	local character = localPlayer.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart")
	if type(index) ~= "number" or not hrp then
		return false
	end
	local at = MapConfig.PlotCFrame(index):PointToObjectSpace((hrp :: BasePart).Position)
	local half = MapConfig.PlotSize / 2 + MapConfig.TapMargin
	return math.abs(at.X) <= half and math.abs(at.Z) <= half and at.Y > -10 and at.Y < 60
end

local function clock(seconds: number): string
	return `{math.floor(seconds // 60)}:{string.format("%02d", math.floor(seconds % 60))}`
end

-- PLOT: teleports you to your plot's tapping spot, facing your ice. The client only asks (GoHome); the server checks the
-- cooldown and that you have a plot and a live character, streams the plot in and moves you (PlazaService); the snow
-- poofs where you leave and arrive (TeleportPoof.client).
local goHome = ReplicatedStorage:WaitForChild("GoHome") :: RemoteEvent
plotButton.Activated:Connect(function()
	goHome:FireServer()
end)

local shown = nil
local lastTarget, pulseAt, pulseKick, pulseSwell = nil, -math.huge, 0, 0
-- the crystal shards flying in from your hits (Juice) bump the counter's crystal as each one lands
local landBump = 0
Juice.SetCounter(crystalIcon, function(strength: number)
	landBump = math.min(landBump + strength, 0.45)
end)
RunService.RenderStepped:Connect(function(dt)
	local windowOpen = UIKit.AnyWindowOpen()
	counter.Visible = not windowOpen
	plotHolder.Visible = not windowOpen
	-- the crystals: count toward the target; a spend (target below) drops at once
	local target = localPlayer:GetAttribute("Crystals")
	if type(target) == "number" then
		local rate = localPlayer:GetAttribute("CrystalsPerSecond") or 0
		if not shown or target < shown then
			shown = target
		else
			shown = math.min(target, shown + math.max((target - shown) * math.min(1, dt * 8), rate * dt))
		end
		crystalsLabel.Text = NumberFormat.Short(shown)
		-- crystals coming in: a small pulse on the counter (the hits' numbers show damage, so this is where earning shows)
		-- (a kick that dies away over Pulse.Seconds, eased in: taps in a row keep it up instead of jerking it)
		local now = os.clock()
		if lastTarget and target > lastTarget and now - pulseAt >= C.Pulse.Every then
			pulseAt = now
			pulseKick = 1
		end
		lastTarget = target
		pulseKick *= math.exp(-dt * 3 / C.Pulse.Seconds)
		pulseSwell += (pulseKick - pulseSwell) * math.min(1, dt * 30)
		landBump *= math.exp(-dt * 12)
		crystalIconPulse.Scale = 1 + C.Pulse.Icon * pulseSwell + landBump
		crystalsPulse.Scale = 1 + C.Pulse.Number * pulseSwell
		rateLabel.Text = "+" .. NumberFormat.Rate(rate) .. "/s"
	end

	-- your block's bar
	local index = localPlayer:GetAttribute("PlotIndex")
	local plots = Workspace:FindFirstChild("Plots")
	local plot = index and plots and plots:FindFirstChild("Plot" .. index)
	local block = plot and plot:FindFirstChild("Block")
	local hp, hpMax = block and block:GetAttribute("Hp"), block and block:GetAttribute("HpMax")
	local stage = block and block:GetAttribute("Stage") or 0
	-- (your contacts' damage shows at once, before the server counts it: IceBlocks' predicted HP and crack stage)
	local ownView = IceBlocks.View(index or 0)
	if ownView and type(ownView.shownHp) == "number" and type(hp) == "number" then
		hp, stage = ownView.shownHp, math.max(stage, ownView.shownStage or 0)
	end
	local present = block ~= nil and block:GetAttribute("Present") == true and type(hp) == "number" and type(hpMax) == "number" and hpMax > 0
	local now = Workspace:GetServerTimeNow()
	local powerEnds = localPlayer:GetAttribute("CometPowerEndsAt")
	local powerLeft = if type(powerEnds) == "number" then math.max(0, powerEnds - now) else 0
	local showBar = present and not windowOpen and inOwnPlot(index)
	local layer = block and block:GetAttribute("Layer") or 1
	-- the final blow: your block waits for your own hit (the bar's word, the prompt over the block, the cue once)
	local awaiting = present and block:GetAttribute("AwaitTap") == true
	local word, image = tapWord()
	if awaiting then
		local key = `{block:GetAttribute("Level")}:{block:GetAttribute("CreatureId")}`
		if readyFor ~= key then
			readyFor = key
			Audio.Play("ReadyChime")
		end
	end
	tapPrompt.Visible = awaiting and showBar and not localPlayer.PlayerGui:FindFirstChild("RouletteReveal")
		and not IceBlocks.Hidden(IceBlocks.View(index or 0)) -- (a grand reveal keeps the next block, and its prompt, away)
		and placeTapPrompt(IceBlocks.View(index or 0), word, image)
	bar:Update(dt, {
		visible = showBar,
		level = block and block:GetAttribute("Level") or localPlayer:GetAttribute("BlockLevel") or 1,
		layer = if LayerConfig.Get(layer) then layer else 1,
		hp = hp or 0,
		hpMax = hpMax or 1,
		stage = stage,
		rarity = block and block:GetAttribute("Rarity"),
		creatureId = block and block:GetAttribute("CreatureId"),
		powerLeft = powerLeft,
		multiplier = localPlayer:GetAttribute("CometPowerMultiplier") or 2,
		reduced = Effects.Reduced(),
		juice = Juice.Enabled(),
		awaitTap = awaiting,
		tapWord = word,
	})

	-- "Too many pets!" just under the bar (at the top when it doesn't show), then the chips row under that
	local data = ClientState.Data()
	local petCount = if data and data.Pets then #data.Pets else 0
	local px = chipsScale.Scale
	local barBottom = if showBar then bar.frame.Position.Y.Offset + bar.frame.AbsoluteSize.Y + 10 * px else 10 * px
	-- the streak meter: just under the bar (where it was, while its shatter or flash plays out after the bar went)
	local streakShown = streakMeter:Wanted() and not windowOpen and (showBar or streakMeter:Busy())
	if streakShown and showBar then
		streakTop = bar.frame.Position.Y.Offset + bar.frame.AbsoluteSize.Y + H.Streak.Hang * px
	end
	streakMeter.frame.Visible = streakShown
	streakMeter.frame.Position = UDim2.new(0.5, 0, 0, streakTop)
	local room = if streakShown and showBar and streakMeter.step >= 1 then StreakMeter.Room() * px else 0
	streakRoom += (room - streakRoom) * math.min(1, dt * 14)
	barBottom += streakRoom
	petsWarning.Visible = petCount > CreatureConfig.Pets.InventorySize and not windowOpen
	petsWarning.Position = UDim2.new(0.5, 0, 0, barBottom)
	if petsWarning.Visible then
		barBottom += W.Height * px + 8 * px
	end
	chips.Position = UDim2.new(0.5, 0, 0, barBottom)
	chips.Visible = not windowOpen
	local headStartTo = localPlayer:GetAttribute("HeadStartTo")
	headStartChip.Visible = type(headStartTo) == "number"
	if headStartChip.Visible then
		setHeadStartChip(`HEAD START  to level {headStartTo}`)
	end
	cometPowerChip.Visible = powerLeft > 0 and not showBar
	if cometPowerChip.Visible then
		setCometPowerChip(`COMET POWER x{localPlayer:GetAttribute("CometPowerMultiplier") or 2}  {clock(powerLeft)}`)
	end
	local potionEndsAt = localPlayer:GetAttribute("LuckPotionEndsAt")
	local potionLeft = if type(potionEndsAt) == "number" and potionEndsAt > 0 then potionEndsAt - now else 0
	potionChip.Visible = potionLeft > 0
	if potionChip.Visible then
		setPotionChip(`LUCK POTION +100%  {clock(potionLeft)}`) -- (never a bare "x2": the rarities get its square root)
	end
	local luckEndsAt = Workspace:GetAttribute("ServerLuckEndsAt")
	local luckLeft = if type(luckEndsAt) == "number" then luckEndsAt - now else 0
	serverLuckChip.Visible = luckLeft > 0
	if serverLuckChip.Visible then
		setServerLuckChip(`SERVER LUCK +{math.floor((Workspace:GetAttribute("ServerLuckBonus") or 1) * 100 + 0.5)}%  {clock(luckLeft)}`)
	end
	luckHolder.Visible = not windowOpen
	side.Visible = sideWanted and not windowOpen
	if luckCaption then
		luckCaption.Text = luckText()
	end
	local friendsHere = localPlayer:GetAttribute("FriendsHere") or 0
	friendBoost.Visible = not windowOpen
	friendLabel.Text = `+{math.floor((SocialRules.FriendMultiplier(friendsHere) - 1) * 100 + 0.5)}%`
	friendLabel.TextColor3 = if friendsHere > 0 then F.Active else F.Idle
	local serverEndsAt = Workspace:GetAttribute("ServerRushEndsAt")
	local serverLeft = if type(serverEndsAt) == "number" then serverEndsAt - now else 0
	serverRushChip.Visible = serverLeft > 0
	if serverRushChip.Visible then
		setServerRushChip(`SERVER RUSH x{Workspace:GetAttribute("ServerRushMultiplier") or 2} crystals  {clock(serverLeft)}`)
	end

	-- REBIRTH's "!"
	local aim = data and RebirthConfig.Goal(data.BlockLevel or localPlayer:GetAttribute("BlockLevel") or 1, data.CrystalsThisRun, data.Rebirths)
	local ready = aim ~= nil and aim.Ready
	-- BUILD's and UPGRADES' "!" (first: the nudge waits while one shows)
	local newWaiting = false
	for _, entry in shopAlerts do
		if windowShown(entry.window) then
			ShopAlertRules.See(entry.keys, entry.seen)
		end
		local show = ClientState.TutorialDone() and ShopAlertRules.Fresh(entry.keys, entry.seen)
		entry.alert.Visible = show
		if show then
			newWaiting = true
			ShowcaseKit.BobAlert(entry.alert, 0.9)
		end
	end
	-- REBIRTH's nudge (it takes the "!"'s place: the gain shows along the tile's top edge)
	local nudging, chime = false, false
	if ClientState.TutorialDone() then
		nudging, chime = ShopAlertRules.StepNudge(nudgeState, data, ready, windowShown("RebirthWindow"), newWaiting)
	end
	if chime then
		Audio.Play("RebirthNudge")
	end
	showNudge(nudging, if nudging then ShopAlertRules.RebirthGain(data) else nil)
	rebirthAlert.Visible = ready and not nudging
	if rebirthAlert.Visible then
		ShowcaseKit.BobAlert(rebirthAlert, 0)
	end
	-- PETS' "!": the inventory nearly full (amber), or over the limit (red); else a Golden combine ready (gold)
	local petsLook = if petCount > CreatureConfig.Pets.InventorySize then "Red"
		elseif petCount >= CreatureConfig.Pets.WarnAt then "Amber"
		elseif goldenReady then "Gold"
		else nil
	petsAlert.Visible = petsLook ~= nil
	if petsLook then
		if petsAlertLook ~= petsLook then
			petsAlertLook = petsLook
			ShowcaseKit.SetAlert(petsAlert, petsLook)
		end
		ShowcaseKit.BobAlert(petsAlert, 1.8)
	end
end)

-- Layout ------------------------------------------------------------------------------------------

-- Everything is placed in screen px from its 1080p design px times the HUD's scale (UIKit.HudPx; the round buttons at
-- least H.Round.MinPx on screen). PC: the counter at the top left with the menu under it and the friend boost in the
-- bottom-left corner. Touch: the menu at the top left, clear of the thumbstick (bottom left) and the jump button
-- (bottom right), the counter beside it just above the thumbstick, the friend boost beside the counter, and DAILY and
-- INVITE in a column on the right.
local function layout()
	local s = UIKit.HudPx()
	local round = math.max(s, H.Round.MinPx / ROUND)
	local touch = UIKit.TouchLayout()
	local screen = UIKit.ScreenSize()
	local margin = math.max(8, (if touch then H.TouchMargin else H.Margin) * s)
	menuScale.Scale = s
	counterScale.Scale = s
	friendScale.Scale = s
	chipsScale.Scale = s
	warningScale.Scale = s
	streakMeter.scale.Scale = s
	sideScale.Scale = s
	plotScale.Scale = s * H.Plot.Size / BUTTON
	gearScale.Scale = round
	luckScale.Scale = round
	-- the block bar, centred: smaller on a narrow screen, so that at its biggest (Comet Power) it stays clear of the
	-- menu (touch) or the counter (PC) on its left and the settings button on its right
	local reachLeft, reachRight = BlockBar.Reach()
	local leftEdge = margin + (if touch then gridWidth else COUNTER.X) * s
	local rightEdge = screen.X - margin - ROUND * round
	local barGap = 8 * s
	bar:SetScale(math.min(s, (screen.X / 2 - leftEdge - barGap) / reachLeft, (rightEdge - screen.X / 2 - barGap) / reachRight))
	bar.frame.Position = UDim2.new(0.5, 0, 0, 10 * s)
	-- the right column: settings, the luck readout, then (touch) DAILY and INVITE
	gear.Position = UDim2.new(1, -margin, 0, margin)
	local luckTop = margin + (ROUND + H.Round.Gap) * round
	luckHolder.Position = UDim2.new(1, -margin, 0, luckTop)
	side.Position = UDim2.new(1, -margin, 0, luckTop + (ROUND + H.Round.Lip) * round + H.Grid.AlertRoom * s)
	plotHolder.Position = UDim2.new(0.5, 0, 1, -(H.Plot.Bottom + H.Tile.Lip) * s)
	placeSideButtons(touch)
	sideWanted = touch
	side.Visible = touch
	if touch then
		menu.Position = UDim2.fromOffset(margin, H.Grid.TouchTop * s)
		local menuRight = margin + gridWidth * s
		local bottom = screen.Y - math.min(screen.Y * H.Thumbstick, H.ThumbstickMax)
		counter.Position = UDim2.fromOffset(menuRight + 14 * s, bottom - COUNTER.Y * s)
		-- (beside the counter, on its row: above it, the chips under the bar ran into it on a small phone)
		friendBoost.AnchorPoint = Vector2.new(0, 0.5)
		friendBoost.Position = UDim2.fromOffset(menuRight + (14 + COUNTER.X + 8) * s, bottom - COUNTER.Y / 2 * s)
	else
		counter.Position = UDim2.fromOffset(margin, 12 * s)
		menu.Position = UDim2.fromOffset(margin, (H.Grid.Top - TOP_ROOM) * s)
		friendBoost.AnchorPoint = Vector2.new(0, 1)
		friendBoost.Position = UDim2.fromOffset(margin, screen.Y - margin)
	end
end
UIKit.OnScreenChanged(layout)
layoutMenu = layout
layout()

-- Gamepad: D-pad left (with nothing selected and no window open) selects the first button; the D-pad
-- then moves round every button on screen, A presses one, B lets go.
local firstButton = grid:FindFirstChild(MENU[1].Name .. "Button")
UserInputService.InputBegan:Connect(function(input, processed)
	if input.KeyCode == Enum.KeyCode.DPadLeft and not processed and not GuiService.SelectedObject and not UIKit.AnyWindowOpen() then
		GuiService.SelectedObject = firstButton
	end
end)

print("[HUD] ready")
