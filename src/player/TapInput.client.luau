-- Tapping the ice (docs/GAME_DESIGN.md, "UI and controls"): inside your plot, a tap anywhere that
-- isn't a button swings your ice pick at the block. Phone: tap; PC: click (Space jumps, as everywhere);
-- gamepad: R2 or A (where you can tap, A taps instead of jumping).
-- The client only counts taps and sends the total every GameConfig.Taps.BatchSeconds (TapBatch);
-- the server caps the rate, decides the damage and pays the crystals. TapFeedback shows the hit at once,
-- and the ice pick in the player's hand (PickService) swings (PickSwing: three animated variants in turn).
-- Outside your plot, a tap counts on a standing Ice Comet you've walked up to (GameConfig.IceComet.Radius): it asks
-- once (CometTap) and CometView plays the hit; the server decides whether you get Comet Power. A tap near a comet
-- but not close enough (GO! lands you a short walk away) says so: "Walk up to the comet, then tap it!".
-- The backpack bar is hidden, so the pick can't be put away.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local GameConfig = require(ReplicatedStorage.GameConfig)
local MapConfig = require(ReplicatedStorage.MapConfig)
local UIKit = require(ReplicatedStorage.UIKit)
local CometView = require(script.Parent.CometView)
local PickSwing = require(script.Parent.PickSwing)
local Spotlight = require(script.Parent.Spotlight)
local TapFeedback = require(script.Parent.TapFeedback)
local Banners = require(script.Parent.Banners)

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("TapBatch") :: RemoteEvent
local cometRemote = ReplicatedStorage:WaitForChild("CometTap") :: RemoteEvent
local TAPS = GameConfig.Taps

local pending = 0
local askedComet, askedAt = nil, 0 -- the comet this client last asked about, and when (one ask per comet; again after
-- a second if the server didn't answer: a request can be dropped while the character is still walking in)
-- The server's tap cap, mirrored here (TapService: MaxPerSecond, with BurstSeconds' worth in hand): a click past
-- it still swings and chips the ice, but it isn't sent and shows no "+N" (the server would ignore it anyway).
local tokens = TAPS.MaxPerSecond * TAPS.BurstSeconds
local tokensAt = os.clock()
local function takeToken(): boolean
	local now = os.clock()
	tokens = math.min(TAPS.MaxPerSecond * TAPS.BurstSeconds, tokens + (now - tokensAt) * TAPS.MaxPerSecond)
	tokensAt = now
	if tokens < 1 then
		return false
	end
	tokens -= 1
	return true
end

pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.Backpack, false)

local function swingPick()
	PickSwing.Swing()
end

local function inOwnPlot(): boolean
	local index = player:GetAttribute("PlotIndex")
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if type(index) ~= "number" or not root then
		return false
	end
	local localPos = MapConfig.PlotCFrame(index):PointToObjectSpace(root.Position)
	local half = MapConfig.PlotSize / 2 + MapConfig.TapMargin
	return math.abs(localPos.X) <= half and math.abs(localPos.Z) <= half
end

-- Outside your plot, a tap counts on a standing Ice Comet you're close to and haven't tapped yet. (Also: how far
-- you are from one you could still tap, for the "walk up to it" hint.)
local function cometDistance(): number?
	local id, spot = CometView.Standing()
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not id or typeof(spot) ~= "Vector3" or not root or player:GetAttribute("CometTapped") == id then
		return nil
	end
	local offset = (root :: BasePart).Position - spot
	return Vector3.new(offset.X, 0, offset.Z).Magnitude
end
local function nearComet(): boolean
	local distance = cometDistance()
	return distance ~= nil and distance <= GameConfig.IceComet.Radius
end
local hintAt = -math.huge

local TAP_INPUTS = {
	[Enum.UserInputType.MouseButton1] = true,
	[Enum.UserInputType.Touch] = true,
}
local TAP_KEYS = {
	[Enum.KeyCode.ButtonR2] = true,
}
-- Gamepad A is also the jump button: where you can tap (your plot, or next to an Ice Comet you haven't tapped) it
-- taps INSTEAD of jumping (a high-priority action that sinks it); anywhere else it jumps as usual. On PC
-- a click taps, so Space always jumps. (Phones keep their jump button.)
local SINK_KEYS = { Enum.KeyCode.ButtonA }

local function tap(screenPosition: Vector2?)
	if UIKit.AnyWindowOpen() or not Spotlight.AllowsTap(screenPosition) then
		return -- (the tutorial's spotlight: only the lit block can be tapped)
	end
	local mine = inOwnPlot()
	if not mine then
		if not nearComet() then
			local distance = cometDistance()
			if distance and distance <= GameConfig.IceComet.Radius * 3 and os.clock() - hintAt > 4 then
				hintAt = os.clock()
				Banners.Toast("Walk up to the comet, then tap it!", "Blue", { { Image = UIKit.IconImage("IceComet") }, "Walk up to the comet, then tap it!" })
			end
			return
		end
		swingPick()
		local id = CometView.Standing()
		if askedComet ~= id or os.clock() - askedAt > 1 then
			askedComet, askedAt = id, os.clock()
			cometRemote:FireServer()
			CometView.Hit()
		end
		return
	end
	swingPick()
	local counted = takeToken()
	if counted then
		pending += 1
	end
	TapFeedback.Tap(screenPosition, counted)
end

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return -- a button, the thumbstick, the chat...
	end
	if TAP_INPUTS[input.UserInputType] then
		tap(Vector2.new(input.Position.X, input.Position.Y))
	elseif input.UserInputType == Enum.UserInputType.Keyboard or input.UserInputType.Name:find("Gamepad") then
		if TAP_KEYS[input.KeyCode] then
			tap(nil)
		end
	end
end)

local function tapsHere(): boolean
	return not UIKit.AnyWindowOpen() and GuiService.SelectedObject == nil and (inOwnPlot() or nearComet())
end
ContextActionService:BindActionAtPriority("IceTapKeys", function(_, inputState)
	if not tapsHere() then
		return Enum.ContextActionResult.Pass -- jump (or press the selected button) as usual
	end
	if inputState == Enum.UserInputState.Begin then
		tap(nil)
	end
	return Enum.ContextActionResult.Sink
end, false, Enum.ContextActionPriority.High.Value, table.unpack(SINK_KEYS))

-- Studio only: the store video's storyboard shots tap through here (VideoTools.client fires VideoTap with a screen point),
-- exactly as a click there would.
if game:GetService("RunService"):IsStudio() then
	local videoTap = Instance.new("BindableEvent")
	videoTap.Name = "VideoTap"
	videoTap.Event:Connect(function(screenPosition)
		tap(if typeof(screenPosition) == "Vector2" then screenPosition else nil)
	end)
	videoTap.Parent = script
end

task.spawn(function()
	while true do
		task.wait(TAPS.BatchSeconds)
		if pending > 0 then
			local count = pending
			pending = 0
			remote:FireServer(count)
		end
	end
end)
