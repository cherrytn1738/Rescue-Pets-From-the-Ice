-- The Ice Comet on your screen (docs/GAME_DESIGN.md, "Social and events"). CometView draws the comet in the world; this
-- tells you about it, without ever blocking play:
--  - When one lands: the screen's edges flash cyan, a big "ICE COMET!" slams in with a small shake and sparkles, with the
--    comet's picture and "Tap it once for x2 breaking!", and a big green GO! (hidden if you're already in the plaza) that
--    asks the server to put you beside the crater (GoHome "Comet": the PLOT button's rules and cooldown). It waits its
--    turn with the other big moments (Banners: never over the rescue banner or the Book card) and holds them while it
--    shows. After a few seconds it shrinks into a chip at the top (the HUD's Chips row) with the comet's time left (and
--    GO! on it), until you tap the comet or it fades.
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
		setChip(`ICE COMET  {math.floor(left // 60)}:{string.format("%02d", math.floor(left % 60))}{if inPlaza() then "" else "   GO!"}`)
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
	group.AnchorPoint = Vector2.new(0.5, 0.5)
	group.Size = UDim2.fromOffset(760, 330)
	group.Active = false
	group.Parent = root
	local scale = Instance.new("UIScale")
	scale.Parent = group
	local screen = UIKit.ScreenSize()
	local fit = math.min(UIKit.MenuScale(), (screen.X - 24) / 760, (screen.Y * 0.8) / 330)
	-- (never over the HUD's menu column: on a narrow screen it moves into the space beside it and shrinks to fit)
	local centreX = screen.X / 2
	local column = player.PlayerGui:FindFirstChild("HUD") and player.PlayerGui.HUD:FindFirstChild("Menu", true)
	if column and column:IsA("GuiObject") and column.AbsoluteSize.X > 0 and column.AbsolutePosition.X - root.AbsolutePosition.X < screen.X * 0.3 then
		local left = column.AbsolutePosition.X + column.AbsoluteSize.X + 8 - root.AbsolutePosition.X
		if centreX - 380 * fit < left then
			fit = math.min(fit, (screen.X - left - 12) / 760)
			centreX = left + (screen.X - left - 12) / 2
		end
	end
	group.Position = UDim2.new(0, centreX, 0.4, 0)
	local picture = ShowcaseKit.Picture(group, "Comet", "IceComet")
	picture.Position, picture.Size = UDim2.fromOffset(110, 92), UDim2.fromOffset(190, 190)
	picture.Rotation = -10
	local title = UIKit.Label(group, "Title", "ICE COMET!", 96, Color3.fromRGB(225, 250, 255))
	title.Position, title.Size = UDim2.fromOffset(200, 22), UDim2.fromOffset(560, 108)
	title.TextXAlignment = Enum.TextXAlignment.Center
	title.TextScaled = true
	title.Outline.Thickness = 7
	local line = UIKit.Label(group, "Line", `Tap it once for x{POWER.PowerMultiplier} breaking!`, 40, UIKit.Colors.Gold)
	line.Position, line.Size = UDim2.fromOffset(200, 132), UDim2.fromOffset(560, 50)
	line.TextXAlignment = Enum.TextXAlignment.Center
	line.TextScaled = true
	local goButton = UIKit.Button(group, "GoButton", "GO!", "Go", 46)
	goButton.AnchorPoint = Vector2.new(0.5, 0)
	goButton.Position, goButton.Size = UDim2.fromOffset(480, 200), UDim2.fromOffset(250, 88)
	goButton.Visible = not inPlaza()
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
			group.Position = UDim2.new(0, centreX + math.random(-7, 7), 0.4, math.random(-5, 5))
			task.wait()
		end
		group.Position = UDim2.new(0, centreX, 0.4, 0)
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
	local move = TweenService:Create(group, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = UDim2.fromOffset(chipAt.X, chipAt.Y) })
	shrink:Play()
	move:Play()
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
