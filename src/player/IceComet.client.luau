-- The Ice Comet on your screen (docs/GAME_DESIGN.md, "Social and events"). CometView draws the comet in the world; this
-- tells you about it, without ever blocking play:
--  - When one lands: the screen's edges flash cyan, a big "Ice Comet!" slams in with a small shake and sparkles, with the
--    comet's picture, the pick and "Tap it once for x2 breaking!", and a chunky green Go! (hidden in the plaza) that
--    asks the server to put you beside the crater (GoHome "Comet": the PLOT button's rules and cooldown). It waits its
--    turn with the other big moments (Banners: never over the rescue banner or the Book card) and holds them while it
--    shows. It keeps clear of the HUD: the menu, the right-hand column and round buttons, the block bar and chips (its
--    look: store-assets/visual-review/ui-redesign/comet/SPEC.md). After a few seconds it shrinks into a chip at the top
--    (the HUD's Chips row) with the comet's time left (and Go! on it), until you tap the comet or it fades.
--  - When your tap gives you Comet Power (the server sets CometTapped): a quick "COMET POWER x2!" burst; the block bar
--    then turns gold (BlockBar).
-- Reduced effects keeps the words and drops the flash and the sparkles.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local GameConfig = require(ReplicatedStorage.GameConfig)
local MapConfig = require(ReplicatedStorage.MapConfig)
local ShowcaseKit = require(ReplicatedStorage.ShowcaseKit)
local UIKit = require(ReplicatedStorage.UIKit)
local UITheme = require(ReplicatedStorage.UITheme)
local Banners = require(script.Parent:WaitForChild("Banners"))
local CometView = require(script.Parent:WaitForChild("CometView"))
local Effects = require(script.Parent:WaitForChild("Effects"))
local ScreenSparks = require(script.Parent:WaitForChild("ScreenSparks"))

local player = Players.LocalPlayer
local state = Workspace:WaitForChild("IceComet")
local goHome = ReplicatedStorage:WaitForChild("GoHome") :: RemoteEvent
local CYAN = Color3.fromRGB(120, 230, 255)
local POWER = GameConfig.IceComet -- (the words say its PowerMultiplier and PowerSeconds)
local HOLD_SECONDS = 3.6 -- the announcement's time on screen before it shrinks into the chip
local WAIT_FOR_TURN = 8 -- seconds it waits at most for the other big moments to finish

CometView.Start()

local _, root = UIKit.Screen("CometAnnounce", 31)

local function inPlaza(): boolean
	local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not hrp then
		return false
	end
	local at = (hrp :: BasePart).Position
	return Vector2.new(at.X, at.Z).Magnitude <= MapConfig.PlazaRadius
end

local function go()
	goHome:FireServer("Comet")
end

local function timeLeft(): number
	local endsAt = state:GetAttribute("EndsAt") or 0
	return math.max(0, endsAt - Workspace:GetServerTimeNow())
end

local function tapped(id: number): boolean
	return player:GetAttribute("CometTapped") == id
end

-- The chip ---------------------------------------------------------------------------------------------

local chips = player:WaitForChild("PlayerGui"):WaitForChild("HUD"):WaitForChild("Root"):WaitForChild("Chips")
local chip, setChip = ShowcaseKit.Chip(chips, "CometChip", "IceComet", "", CYAN)
chip.LayoutOrder = 1
chip.Visible = false
UIKit.MarkSelectable(chip)
chip.Activated:Connect(function()
	if not inPlaza() then
		go()
	end
end)
local chipId = nil -- the comet the chip is for

RunService.Heartbeat:Connect(function()
	local id = CometView.Standing()
	if chipId and (id ~= chipId or tapped(chipId)) then
		chipId = nil
	end
	chip.Visible = chipId ~= nil
	if chipId then
		local left = timeLeft()
		setChip(`Ice Comet  {math.floor(left // 60)}:{string.format("%02d", math.floor(left % 60))}{if inPlaza() then "" else "   Go!"}`)
	end
end)

-- The announcement --------------------------------------------------------------------------------------

local function edgeFlash()
	for _, side in { { Vector2.new(0, 0), UDim2.new(0.22, 0, 1, 0), 0 }, { Vector2.new(1, 0), UDim2.new(0.22, 0, 1, 0), 180 },
		{ Vector2.new(0, 0), UDim2.new(1, 0, 0.25, 0), 90 }, { Vector2.new(0, 1), UDim2.new(1, 0, 0.25, 0), -90 } } do
		local edge = Instance.new("Frame")
		edge.Name = "EdgeFlash"
		edge.AnchorPoint = side[1]
		edge.Position = UDim2.fromScale(side[1].X, side[1].Y)
		edge.Size = side[2]
		edge.BackgroundColor3 = CYAN
		edge.BorderSizePixel = 0
		edge.Active = false
		edge.Parent = root
		local fade = Instance.new("UIGradient")
		fade.Rotation = side[3]
		fade.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 1) })
		fade.Parent = edge
		local tween = TweenService:Create(edge, TweenInfo.new(1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 })
		tween:Play()
		tween.Completed:Once(function()
			edge:Destroy()
		end)
	end
end

-- The HUD's friend boost line fades out while the announcement covers it (on a phone the announcement's room reaches
-- down past it), then back in. (The HUD owns its Visible, so this fades it: every text, picture, line and background
-- in it to see-through and back; the invite "+" takes no clicks meanwhile.)
local FADE_SECONDS = 0.25
local friendFade = nil -- { [instance] = { [property] = its own value } } while it's faded
local friendPlus, friendPlusInteractable = nil, true -- the invite "+" while faded, and whether it took clicks
local function friendBoostLine(): GuiObject?
	local hud = player.PlayerGui:FindFirstChild("HUD")
	local line = hud and hud:FindFirstChild("Root") and hud.Root:FindFirstChild("FriendBoost")
	return if line and line:IsA("GuiObject") then line else nil
end
local function setFriendFade(amount: number)
	for item, values in friendFade or {} do
		for property, own in values do
			(item :: any)[property] = own + (1 - own) * amount
		end
	end
end
local function fadeFriendBoost(out: boolean)
	local line = friendBoostLine()
	if out then
		if friendFade or not line then
			return
		end
		friendFade = {}
		for _, item in { line, table.unpack(line:GetDescendants()) } do
			local values = {}
			if item:IsA("TextLabel") or item:IsA("TextButton") then
				values.TextTransparency = item.TextTransparency
			end
			if item:IsA("ImageLabel") or item:IsA("ImageButton") then
				values.ImageTransparency = item.ImageTransparency
			end
			if item:IsA("GuiObject") and item.BackgroundTransparency < 1 then
				values.BackgroundTransparency = item.BackgroundTransparency
			end
			if item:IsA("UIStroke") then
				values.Transparency = item.Transparency
			end
			if next(values) then
				friendFade[item] = values
			end
		end
		local plus = line:FindFirstChild("InvitePlus")
		if plus and plus:IsA("GuiObject") then
			friendPlus, friendPlusInteractable = plus, plus.Interactable
			plus.Interactable = false
		end
	elseif not friendFade then
		return
	end
	local started = os.clock()
	repeat
		local t = math.min(1, (os.clock() - started) / FADE_SECONDS)
		setFriendFade(if out then t else 1 - t)
		RunService.RenderStepped:Wait()
	until t >= 1
	if not out then
		friendFade = nil
		if friendPlus and friendPlus.Parent then
			friendPlus.Interactable = friendPlusInteractable
		end
		friendPlus = nil
	end
end
-- Whether a box on the screen (absolute pixels) covers the friend boost line.
local function coversFriendBoost(from: Vector2, to: Vector2): boolean
	local line = friendBoostLine()
	if not line or not line.Visible or line.AbsoluteSize.X <= 0 then
		return false
	end
	local at, size = line.AbsolutePosition, line.AbsoluteSize
	return from.X < at.X + size.X and to.X > at.X and from.Y < at.Y + size.Y and to.Y > at.Y
end

local function announce(id: number)
	-- wait its turn: never over the rescue banner, the Book card or another big moment
	local waited = os.clock()
	while not Banners.Free() and os.clock() - waited < WAIT_FOR_TURN do
		task.wait(0.2)
	end
	if CometView.Standing() ~= id or tapped(id) then
		return
	end
	Banners.Hold()
	local reduced = Effects.Reduced()
	if not reduced then
		edgeFlash()
	end
	local group = Instance.new("Frame")
	group.Name = "Announcement"
	group.BackgroundTransparency = 1
	group.AnchorPoint = Vector2.new(0.5, 0)
	group.Size = UDim2.fromOffset(760, 300)
	group.Active = false
	group.Parent = root
	local scale = Instance.new("UIScale")
	scale.Parent = group
	local screen = UIKit.ScreenSize()
	local showGo = not inPlaza()
	local height = if showGo then 300 else 196 -- (its words, and the Go! button under them)
	local fit = math.min(UIKit.MenuScale(), (screen.X - 24) / 760, (screen.Y * 0.8) / height)
	-- (never over the HUD: on a narrow screen it moves into the room between the menu on the left and the column and
	-- round buttons on the right, and between the block bar and its chips above and PLOT below, shrinking to fit there;
	-- Go! stays 44 px tall at least)
	local left, right = 12, screen.X - 12
	local top, bottom = 12, screen.Y - 12
	local hudRoot = player.PlayerGui:FindFirstChild("HUD") and player.PlayerGui.HUD:FindFirstChild("Root")
	local function onScreen(item: Instance?): boolean
		return item ~= nil and item:IsA("GuiObject") and item.Visible and item.AbsoluteSize.X > 0
	end
	local function rect(item: GuiObject): (number, number, number, number)
		local at = item.AbsolutePosition - root.AbsolutePosition
		return at.X, at.Y, at.X + item.AbsoluteSize.X, at.Y + item.AbsoluteSize.Y
	end
	local column = hudRoot and hudRoot:FindFirstChild("Menu", true)
	if onScreen(column) then
		local x0, _, x1 = rect(column)
		if x0 < screen.X * 0.3 then
			left = x1 + 8
		end
	end
	for _, name in { "SideColumn", "SettingsButton", "LuckHolder" } do
		local item = hudRoot and hudRoot:FindFirstChild(name, true)
		if onScreen(item) then
			local x0 = rect(item)
			if x0 > screen.X * 0.6 then
				right = math.min(right, x0 - 8)
			end
		end
	end
	for _, name in { "BlockBar", "PetsWarning", "Chips" } do
		local item = hudRoot and hudRoot:FindFirstChild(name)
		if onScreen(item) and item.AbsoluteSize.Y > 0 then
			local _, _, _, y1 = rect(item)
			if y1 < screen.Y * 0.5 then
				top = math.max(top, y1 + 8)
			end
		end
	end
	local plot = hudRoot and hudRoot:FindFirstChild("PlotHolder", true)
	if onScreen(plot) then
		local _, y0 = rect(plot)
		if y0 > screen.Y * 0.5 then
			bottom = math.min(bottom, y0 - 8)
		end
	end
	fit = math.min(fit, (right - left) / 760, (bottom - top) / height)
	if showGo then
		fit = math.max(fit, 44 / 96)
	end
	local centreX = math.clamp(screen.X / 2, left + 380 * fit, math.max(left + 380 * fit, right - 380 * fit))
	local topY = math.clamp(screen.Y * 0.4 - height * fit / 2, top, math.max(top, bottom - height * fit))
	group.Position = UDim2.fromOffset(centreX, topY)
	local origin = root.AbsolutePosition
	if coversFriendBoost(origin + Vector2.new(centreX - 380 * fit, topY), origin + Vector2.new(centreX + 380 * fit, topY + height * fit)) then
		task.spawn(fadeFriendBoost, true)
	end
	local picture = ShowcaseKit.Picture(group, "Comet", "IceComet")
	picture.Position, picture.Size = UDim2.fromOffset(110, 92), UDim2.fromOffset(190, 190)
	picture.Rotation = -10
	-- the title: white fading to ice cyan with a heavy outline, as the HUD's counter
	local title = UIKit.Label(group, "Title", "Ice Comet!", 96, Color3.new(1, 1, 1))
	title.Position, title.Size = UDim2.fromOffset(200, 22), UDim2.fromOffset(560, 108)
	title.TextXAlignment = Enum.TextXAlignment.Center
	title.TextScaled = true
	title.Outline.Color, title.Outline.Thickness = UITheme.Panel.Colours.Outline, 8
	UIKit.Gradient(title, UITheme.Hud.Counter.NumberFade[1], UITheme.Hud.Counter.NumberFade[2])
	-- the pick and what a tap gives
	local lineRow = Instance.new("Frame")
	lineRow.Name = "LineRow"
	lineRow.BackgroundTransparency = 1
	lineRow.Position, lineRow.Size = UDim2.fromOffset(200, 128), UDim2.fromOffset(560, 58)
	lineRow.Parent = group
	local rowLayout = Instance.new("UIListLayout")
	rowLayout.FillDirection = Enum.FillDirection.Horizontal
	rowLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	rowLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	rowLayout.SortOrder = Enum.SortOrder.LayoutOrder
	rowLayout.Padding = UDim.new(0, 8)
	rowLayout.Parent = lineRow
	local pick = ShowcaseKit.Picture(lineRow, "Breaking", "Breaking")
	pick.Size = UDim2.fromOffset(60, 60)
	pick.LayoutOrder = 1
	local line = UIKit.Label(lineRow, "Line", `Tap it once for x{POWER.PowerMultiplier} breaking!`, 38, UITheme.Panel.Colours.Amount)
	line.AutomaticSize = Enum.AutomaticSize.X
	line.Size = UDim2.fromOffset(0, 50)
	line.TextTruncate = Enum.TextTruncate.None
	line.Outline.Color, line.Outline.Thickness = UITheme.Panel.Colours.Outline, 5
	line.LayoutOrder = 2
	local goButton = UIKit.Button(group, "GoButton", "Go!", "Go", 46)
	UIKit.Chunky(goButton)
	goButton.AnchorPoint = Vector2.new(0.5, 0)
	goButton.Position, goButton.Size = UDim2.fromOffset(480, 196), UDim2.fromOffset(250, 96)
	goButton.Visible = showGo
	goButton.Activated:Connect(function()
		go()
		goButton.Visible = false
	end)
	-- it slams in, with a small shake and sparkles
	scale.Scale = fit * 2.4
	local slam = TweenService:Create(scale, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = fit })
	slam:Play()
	slam.Completed:Wait()
	if not reduced then
		ScreenSparks.Burst(group, Vector2.new(480, 76), 26, { Colours = { CYAN, Color3.fromRGB(255, 230, 120), Color3.new(1, 1, 1) }, Distance = 260, Size = 26, Seconds = 0.9 })
		local shakeUntil = os.clock() + 0.3
		while os.clock() < shakeUntil do
			group.Position = UDim2.fromOffset(centreX + math.random(-7, 7), topY + math.random(-5, 5))
			task.wait()
		end
		group.Position = UDim2.fromOffset(centreX, topY)
	end
	-- hold, then shrink into the chip at the top
	local holdUntil = os.clock() + HOLD_SECONDS
	while os.clock() < holdUntil and CometView.Standing() == id and not tapped(id) do
		goButton.Visible = goButton.Visible and not inPlaza()
		task.wait(0.1)
	end
	chipId = if CometView.Standing() == id and not tapped(id) then id else nil
	local chipAt = chip.AbsolutePosition + chip.AbsoluteSize / 2 - root.AbsolutePosition
	if chipAt.Y <= 0 then
		chipAt = Vector2.new(root.AbsoluteSize.X / 2, 30)
	end
	local shrink = TweenService:Create(scale, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = fit * 0.12 })
	-- (the group hangs from its top centre: its top goes half its shrunk height above the chip, so its middle lands on it)
	local move = TweenService:Create(group, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = UDim2.fromOffset(chipAt.X, chipAt.Y - height * fit * 0.12 / 2) })
	shrink:Play()
	move:Play()
	task.spawn(fadeFriendBoost, false) -- (the friend boost line comes back as the announcement leaves)
	shrink.Completed:Wait()
	group:Destroy()
	Banners.Release()
end

local announced = state:GetAttribute("Id") or 0
local function onComet()
	local id = state:GetAttribute("Id") or 0
	if state:GetAttribute("State") ~= "Landed" or id == announced then
		return
	end
	announced = id
	local landsAt = state:GetAttribute("LandsAt") or 0
	if Workspace:GetServerTimeNow() - landsAt < 5 then
		task.spawn(announce, id)
	elseif not tapped(id) then
		chipId = id -- (joined while one stands: just the chip)
	end
end
state:GetAttributeChangedSignal("State"):Connect(onComet)
state:GetAttributeChangedSignal("Id"):Connect(onComet)
onComet()

-- Comet Power -------------------------------------------------------------------------------------------

player:GetAttributeChangedSignal("CometTapped"):Connect(function()
	local reduced = Effects.Reduced()
	local times = player:GetAttribute("CometPowerMultiplier") or POWER.PowerMultiplier
	Banners.Big(`COMET POWER x{times}!`, `Breaking x{times} for {POWER.PowerSeconds} seconds`, Color3.fromRGB(255, 225, 100), 1.5, function(frame)
		if not reduced then
			ScreenSparks.Burst(frame, Vector2.new(450, 60), 24, { Distance = 300, Size = 24, Seconds = 0.9 })
		end
		return nil
	end)
end)
