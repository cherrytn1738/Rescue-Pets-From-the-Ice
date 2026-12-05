-- The HUD (docs/GAME_DESIGN.md, "UI and controls"): the menu buttons down the left edge (BUILD, UPGRADES, PETS, BOOK,
-- REBIRTH, SHOP, CODES), the big PLOT button at the bottom middle, the settings gear, the crystal counter in the bottom-left corner, your ice block's bar at
-- the top centre (BlockBar), and a row of chips under it (Chips: the Ice Comet's, IceComet.client; boosts running).
--
--   Menu (left edge): a grid of big square buttons, two to a row. Each window finds its button by name
--     (UIKit.MenuButton("Shop") finds "ShopButton") and opens itself. On touch screens (and Studio's pretend phone
--     screen, StudioScreenSize) the menu sits at the top left, clear of the thumbstick and the jump button. When a
--     rebirth is ready, a glowing "!" bubble bounces on REBIRTH; from CreatureConfig.Pets.WarnAt pets one bounces on PETS
--     (amber; red once over the inventory size), and a gold one while five copies of a pet could become Golden
--     (PetRules.GoldenReady; the inventory warning comes first).
--   Crystal counter (bottom left): a big crystal, the amount, "+N/s" under it, counting smoothly toward the server's
--     display copies (the Crystals and CrystalsPerSecond attributes). Never over the menu; on touch screens it sits
--     above the thumbstick. Hidden while a window is open.
--   Block bar (top centre, under Roblox's top bar): only while you're in your own plot.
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
local ShowcaseKit = require(ReplicatedStorage.ShowcaseKit)
local SocialRules = require(ReplicatedStorage.SocialRules)
local UIKit = require(ReplicatedStorage.UIKit)
local BlockBar = require(script.Parent:WaitForChild("BlockBar"))
local ClientState = require(script.Parent:WaitForChild("ClientState"))
local Effects = require(script.Parent:WaitForChild("Effects"))
local IceBlocks = require(script.Parent:WaitForChild("IceBlocks"))

local BUTTON = 104 -- the grid's squares, in HUD units
local GAP = 14 -- (room for the pictures poking out of each button's top)
local TOP_ROOM = 20 -- the top row's pictures poke above the grid
local COLUMNS = 2
local COUNTER = Vector2.new(400, 104) -- the crystal counter, in HUD units
local THUMBSTICK = 0.36 -- touch screens: the bottom share of the screen kept for the thumbstick (at most 170 px)
local PLOT = 124 -- the PLOT button at the bottom middle, in HUD units (between the thumbstick and the jump button on phones)
-- Each button: its name (the window looks for <Name>Button), its picture (a UITheme.Icons key; the
-- word alone until the icon is uploaded), its caption and its card palette.
local MENU = {
	{ Name = "Build", Icon = "Build", Text = "BUILD", Palette = "Orange" },
	{ Name = "Upgrades", Icon = "Upgrades", Text = "UPGRADES", Palette = "Green" },
	{ Name = "Pets", Icon = "Pets", Text = "PETS", Palette = "Pink" },
	{ Name = "Book", Icon = "Book", Text = "BOOK", Palette = "Teal" },
	{ Name = "Rebirth", Icon = "Rebirth", Text = "REBIRTH", Palette = "Purple" },
	{ Name = "Shop", Icon = "Shop", Text = "SHOP", Palette = "Glacier" },
	{ Name = "Daily", Icon = "Daily", Text = "DAILY", Palette = "Gold" }, -- (the 7-day calendar: DailyWindow.client, its "!")
	{ Name = "Codes", Icon = "Codes", Text = "CODES", Palette = "Slate" },
	-- (shown only while Roblox lets this player send invites: InviteButton.client)
	{ Name = "Invite", Icon = "Invite", Text = "INVITE", Palette = "Teal", Hidden = true },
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
menu.Size = UDim2.fromOffset(gridWidth, TOP_ROOM + gridHeight)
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
for order, def in MENU do
	local button = ShowcaseKit.HudButton(grid, def.Name .. "Button", Icons[def.Icon], def.Text, def.Palette)
	button.LayoutOrder = order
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
	menu.Size = UDim2.fromOffset(gridWidth, TOP_ROOM + gridHeight)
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

-- A "!" bubble on a menu button: a glowing circle in the corner, gently bouncing while it shows. REBIRTH's is gold (a
-- rebirth is ready); PETS' amber from CreatureConfig.Pets.WarnAt pets, red past the inventory size.
local function makeBubble(button: GuiObject, name: string)
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.BackgroundColor3 = Color3.new(1, 1, 1)
	frame.Size = UDim2.fromOffset(46, 46)
	frame.Position = UDim2.new(1, -6, 0, 8)
	frame.ZIndex = 20
	frame.Visible = false
	frame.Parent = button
	UIKit.Corner(frame, 23)
	local rim = UIKit.Stroke(frame, UIKit.Colors.Outline, 4)
	local gradient = UIKit.Gradient(frame, Color3.fromRGB(255, 240, 140), Color3.fromRGB(255, 150, 40))
	local text = UIKit.Label(frame, "Mark", "!", 36)
	text.Size = UDim2.fromScale(1, 1)
	text.TextXAlignment = Enum.TextXAlignment.Center
	text.ZIndex = 21
	local glow = Instance.new("ImageLabel")
	glow.Name = "Glow"
	glow.BackgroundTransparency = 1
	glow.Image = require(ReplicatedStorage.IceLooks).Textures.Glow or ""
	glow.ImageColor3 = Color3.fromRGB(255, 220, 110)
	glow.AnchorPoint = Vector2.new(0.5, 0.5)
	glow.Position = UDim2.fromScale(0.5, 0.5)
	glow.Size = UDim2.fromScale(2.2, 2.2)
	glow.ZIndex = 19
	glow.Parent = frame
	return { frame = frame, rim = rim, gradient = gradient, glow = glow }
end

-- (its look while it shows: the bounce, the rim, the glow's pulse)
local function bounceBubble(bubble, phase: number)
	local t = os.clock() + phase
	bubble.frame.Position = UDim2.new(1, -6, 0, 8 - math.abs(math.sin(t * 3)) * 8)
	bubble.frame.Rotation = math.sin(t * 3) * 6
	bubble.glow.ImageTransparency = 0.35 + 0.25 * math.sin(t * 5)
	bubble.rim.Thickness = 4
end

local rebirthBubble = makeBubble(grid:WaitForChild("RebirthButton"), "ReadyBubble")
local petsBubble = makeBubble(grid:WaitForChild("PetsButton"), "FullBubble")
local PETS_AMBER = { Color3.fromRGB(255, 225, 120), Color3.fromRGB(255, 160, 40), Color3.fromRGB(255, 200, 90) }
local PETS_RED = { Color3.fromRGB(255, 140, 130), Color3.fromRGB(220, 40, 50), Color3.fromRGB(255, 90, 80) }
local PETS_GOLDEN = { Color3.fromRGB(255, 250, 190), Color3.fromRGB(255, 196, 30), Color3.fromRGB(255, 236, 120) }
-- whether any pet could become Golden now (worked out when the save changes, not every frame)
local goldenReady = false
ClientState.Changed(function(data)
	goldenReady = data ~= nil and data.Pets ~= nil and next(PetRules.GoldenReady(data.Pets)) ~= nil
end)
local petsBubbleLook = nil

-- PLOT (bottom middle): one big button with the igloo, on its own so it's easy to find and reach with a thumb. (Roblox's
-- backpack bar, which would sit there, is hidden: TapInput.client; the tool is given by script.)
local plotHolder = Instance.new("Frame")
plotHolder.Name = "PlotHolder"
plotHolder.BackgroundTransparency = 1
plotHolder.AnchorPoint = Vector2.new(0.5, 1)
plotHolder.Position = UDim2.new(0.5, 0, 1, -10)
plotHolder.Size = UDim2.fromOffset(PLOT, PLOT)
plotHolder.Parent = root
local plotScale = Instance.new("UIScale")
plotScale.Parent = plotHolder
local plotButton = ShowcaseKit.HudButton(plotHolder, "PlotButton", Icons.Home, "PLOT", "Ice")
plotButton.Size = UDim2.fromScale(1, 1)

-- The crystal counter (bottom left) ------------------------------------------------------------------

local counter = Instance.new("Frame")
counter.Name = "Counter"
counter.BackgroundTransparency = 1
counter.AnchorPoint = Vector2.new(0, 1)
counter.Size = UDim2.fromOffset(COUNTER.X, COUNTER.Y)
counter.Parent = root
local counterScale = Instance.new("UIScale")
counterScale.Parent = counter
local crystalIcon = ShowcaseKit.Picture(counter, "Icon", "Crystal")
crystalIcon.AnchorPoint = Vector2.new(0, 0.5)
crystalIcon.Position = UDim2.new(0, -4, 0.5, 0)
crystalIcon.Size = UDim2.fromOffset(104, 104)
local crystalsLabel = UIKit.Label(counter, "Crystals", "0", 58)
crystalsLabel.Position, crystalsLabel.Size = UDim2.fromOffset(100, 0), UDim2.new(1, -100, 0, 64)
crystalsLabel.TextTruncate = Enum.TextTruncate.None
local rateLabel = UIKit.Label(counter, "Rate", "+0/s", 30, UIKit.Colors.Gold)
rateLabel.Position, rateLabel.Size = UDim2.fromOffset(104, 64), UDim2.new(1, -104, 0, 34)
rateLabel.TextTruncate = Enum.TextTruncate.None

-- The block bar (top centre) and the chips under it -----------------------------------------------------

local bar = BlockBar.new(root)
bar.frame.Position = UDim2.new(0.5, 0, 0, 6)
local TapFeedback = require(script.Parent:WaitForChild("TapFeedback"))
TapFeedback.Tapped:Connect(function()
	bar:Hit(Effects.Reduced())
end)

local chips = Instance.new("Frame")
chips.Name = "Chips"
chips.BackgroundTransparency = 1
chips.AnchorPoint = Vector2.new(0.5, 0)
chips.Size = UDim2.fromOffset(900, 50)
chips.Parent = root
local chipsScale = Instance.new("UIScale")
chipsScale.Parent = chips
local chipsLayout = Instance.new("UIListLayout")
chipsLayout.FillDirection = Enum.FillDirection.Horizontal
chipsLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
chipsLayout.SortOrder = Enum.SortOrder.LayoutOrder
chipsLayout.Padding = UDim.new(0, 10)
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
-- your Roblox friends in this server: +10% crystals each (SocialService's FriendsHere attribute)
local friendsChip, setFriendsChip = ShowcaseKit.Chip(chips, "FriendsChip", "Friends", "", Color3.fromRGB(255, 190, 235))
friendsChip.LayoutOrder = 1
friendsChip.Visible = false
friendsChip.Active = false
friendsChip.Selectable = false -- (a label, not a control: the gamepad skips it)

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
	local top = bar.frame.AbsolutePosition.Y + bar.frame.AbsoluteSize.Y
	for _, chip in chips:GetChildren() do
		if chip:IsA("GuiObject") and chip.Visible then
			top = math.max(top, chip.AbsolutePosition.Y + chip.AbsoluteSize.Y)
		end
	end
	top = top - origin.Y + 10 + height * 1.12 -- (its bottom edge: room for the whole prompt, bounced, under the bar)
	local bottom = plotHolder.AbsolutePosition.Y - origin.Y - 10
	local y = point.Y - GuiService:GetGuiInset().Y - origin.Y - 8 -- (the HUD starts under Roblox's top bar)
	y = math.clamp(y, top, math.max(top, bottom))
	local x = math.clamp(point.X - origin.X, width / 2 + 8, area.X - width / 2 - 8)
	tapPrompt.Position = UDim2.fromOffset(x, y - bounce * height * 0.12)
	tapPromptScale.Scale = 1 + 0.08 * bounce
	return true
end

-- The settings gear, top right.
local gear = UIKit.Button(root, "SettingsButton", "⚙", "Frost", 34)
gear.AnchorPoint = Vector2.new(1, 0)
gear.Position = UDim2.new(1, -12, 0, 6)
gear.Size = UDim2.fromOffset(58, 58)
local gearScale = Instance.new("UIScale")
gearScale.Parent = gear

-- The luck readout (docs/GAME_DESIGN.md "Luck"), under the gear: the clover and "x2.5", the player's luck as the server
-- works it out (the Luck attribute: LuckService). It opens the Luck panel (LuckWindow.client finds it by name).
local luckHolder = Instance.new("Frame")
luckHolder.Name = "LuckHolder"
luckHolder.BackgroundTransparency = 1
luckHolder.AnchorPoint = Vector2.new(1, 0)
luckHolder.Position = UDim2.new(1, -12, 0, 6 + 58 + 10)
luckHolder.Size = UDim2.fromOffset(84, 84)
luckHolder.Parent = root
local luckScale = Instance.new("UIScale")
luckScale.Parent = luckHolder

-- Touch screens: DAILY and INVITE move out of the menu into a column on the right, under the luck readout (a phone
-- has room for four rows of menu buttons, and a fifth would run off the bottom). Same buttons, same names.
local SIDE_BUTTONS = { "DailyButton", "InviteButton" }
local side = Instance.new("Frame")
side.Name = "SideColumn"
side.BackgroundTransparency = 1
side.AnchorPoint = Vector2.new(1, 0)
side.Size = UDim2.fromOffset(BUTTON, BUTTON * 2 + GAP)
side.Parent = root
local sideScale = Instance.new("UIScale")
sideScale.Parent = side
local sideList = Instance.new("UIListLayout")
sideList.Padding = UDim.new(0, GAP)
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
local luckButton = ShowcaseKit.HudButton(luckHolder, "LuckButton", Icons.Luck, "x1", "Upgrades")
luckButton.Size = UDim2.fromScale(1, 1)
local luckCaption = luckButton.Visual:FindFirstChild("Label") :: TextLabel?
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
		rateLabel.Text = "+" .. NumberFormat.Rate(rate) .. "/s"
	end

	-- your block's bar
	local index = localPlayer:GetAttribute("PlotIndex")
	local plots = Workspace:FindFirstChild("Plots")
	local plot = index and plots and plots:FindFirstChild("Plot" .. index)
	local block = plot and plot:FindFirstChild("Block")
	local hp, hpMax = block and block:GetAttribute("Hp"), block and block:GetAttribute("HpMax")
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
		stage = block and block:GetAttribute("Stage") or 0,
		rarity = block and block:GetAttribute("Rarity"),
		creatureId = block and block:GetAttribute("CreatureId"),
		powerLeft = powerLeft,
		multiplier = localPlayer:GetAttribute("CometPowerMultiplier") or 2,
		reduced = Effects.Reduced(),
		awaitTap = awaiting,
		tapWord = word,
	})

	-- the chips row: under the bar when it shows, else at the top
	local barBottom = if showBar then 6 + bar.frame.AbsoluteSize.Y + 8 else 8
	chips.Position = UDim2.new(0.5, 0, 0, barBottom)
	chips.Visible = not windowOpen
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
	friendsChip.Visible = friendsHere > 0
	if friendsChip.Visible then
		setFriendsChip(`FRIENDS +{math.floor((SocialRules.FriendMultiplier(friendsHere) - 1) * 100 + 0.5)}%`)
	end
	local serverEndsAt = Workspace:GetAttribute("ServerRushEndsAt")
	local serverLeft = if type(serverEndsAt) == "number" then serverEndsAt - now else 0
	serverRushChip.Visible = serverLeft > 0
	if serverRushChip.Visible then
		setServerRushChip(`SERVER RUSH x{Workspace:GetAttribute("ServerRushMultiplier") or 2} crystals  {clock(serverLeft)}`)
	end

	-- REBIRTH's "!" bubble
	local data = ClientState.Data()
	local aim = data and RebirthConfig.Goal(data.BlockLevel or localPlayer:GetAttribute("BlockLevel") or 1, data.CrystalsThisRun)
	local ready = aim ~= nil and aim.Ready
	rebirthBubble.frame.Visible = ready
	if ready then
		bounceBubble(rebirthBubble, 0)
	end
	-- PETS' "!": the inventory nearly full (amber), or over the limit (red); else a Golden combine ready (gold)
	local petCount = if data and data.Pets then #data.Pets else 0
	local petsLook = if petCount > CreatureConfig.Pets.InventorySize then PETS_RED
		elseif petCount >= CreatureConfig.Pets.WarnAt then PETS_AMBER
		elseif goldenReady then PETS_GOLDEN
		else nil
	petsBubble.frame.Visible = petsLook ~= nil
	if petsLook then
		if petsBubbleLook ~= petsLook then
			petsBubbleLook = petsLook
			petsBubble.gradient.Color = ColorSequence.new(petsLook[1], petsLook[2])
			petsBubble.glow.ImageColor3 = petsLook[3]
		end
		bounceBubble(petsBubble, 0.6)
	end
end)

-- Layout ------------------------------------------------------------------------------------------

-- Where the menu sits, in the HUD's own pixels: { left, top, right, bottom }.
local function menuRect(scale: number, touch: boolean, screen: Vector2)
	local width, height = gridWidth * scale, (TOP_ROOM + gridHeight) * scale
	if touch then
		return { 12, 6, 12 + width, 6 + height }
	end
	local centre = screen.Y * 0.46
	return { 14, centre - height / 2, 14 + width, centre + height / 2 }
end

local function layout()
	local scale = UIKit.HudScale()
	menuScale.Scale = scale
	counterScale.Scale = scale
	gearScale.Scale = scale
	luckScale.Scale = scale
	luckHolder.Position = UDim2.new(1, -12, 0, 6 + (58 + 10) * scale)
	sideScale.Scale = scale
	side.Position = UDim2.new(1, -12, 0, 6 + (58 + 10 + 84 + 12) * scale)
	chipsScale.Scale = scale
	plotScale.Scale = scale
	bar:SetScale(scale)
	local touch = UIKit.TouchLayout()
	local screen = UIKit.ScreenSize()
	placeSideButtons(touch)
	sideWanted = touch
	side.Visible = touch
	if touch then
		-- Touch: the top left, clear of the thumbstick (bottom left) and the jump button (bottom right).
		menu.AnchorPoint = Vector2.new(0, 0)
		menu.Position = UDim2.fromOffset(12, 6)
	else
		menu.AnchorPoint = Vector2.new(0, 0.5)
		menu.Position = UDim2.new(0, 14, 0.46, 0)
	end
	-- the counter: the bottom-left corner (above the thumbstick on touch screens), never over the menu
	local width, height = COUNTER.X * scale, COUNTER.Y * scale
	local bottom = if touch then screen.Y - math.min(screen.Y * THUMBSTICK, 170) else screen.Y - 12
	local left = 14
	local m = menuRect(scale, touch, screen)
	if left < m[3] and left + width > m[1] and bottom - height < m[4] and bottom > m[2] then
		left = m[3] + 12 -- (beside the menu's column)
	end
	counter.Position = UDim2.fromOffset(left, bottom)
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
