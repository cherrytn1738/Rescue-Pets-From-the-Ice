-- Tapping the ice (docs/GAME_DESIGN.md, "UI and controls"): inside your plot, a tap anywhere that
-- isn't a button swings your ice pick at the block. Phone: tap; PC: click (Space jumps, as everywhere);
-- gamepad: R2 or A (where you can tap, A taps instead of jumping).
-- A tap swings the tool in the player's hand (PickService; PickSwing: its family's variants in turn), and the hit comes
-- at the swing's contact, not on the click (store-assets/visual-review/swings/SWING_SPEC.md): there the tap is counted
-- (the cap checked) and TapFeedback shows it. The client only counts taps and sends the total every
-- GameConfig.Taps.BatchSeconds (TapBatch, with the batch's sequence number: the server answers with TapSeq, which ends
-- the predicted HP of those taps; and the Rhythm Streak's strike count, SwingStreak.Claim); the server caps the rate,
-- decides the damage (the streak's too) and pays the crystals.
-- The final blow (SWING_SPEC section 10): a swing whose contact is predicted to break the block is the finisher
-- (PickSwing, asked through TapFeedback.FinalNext as it starts), and at a contact that breaks it (TapFeedback: hit.Final,
-- the crack burst) the taps waiting are sent at once, not at the next batch.
-- Reach (SWING_SPEC section 6, SwingReach): every swing at your block turns you to face it; a tap from out of reach
-- dashes you in to your tool's strike distance (its swing timed so the contact comes as the dash ends; clicks during
-- the dash wait for it; any move input cancels the dash and those clicks), one from too close steps you back, and one
-- from too far (SwingConfig.Reach.DashFrom) only says "Get closer". While you walk, a click swings where you are. A
-- contact counts only if the tool reached the ice
-- (SwingRules.Counts): one that didn't shows no hit and isn't sent, so a tap shown as a hit is one the server takes
-- (TapService's MaxDistance is well beyond the reach).
-- Outside your plot, a tap counts on a standing Ice Comet you've walked up to (GameConfig.IceComet.Radius): it asks
-- once (CometTap) and CometView plays the hit at the swing's contact; the server decides whether you get Comet Power. A
-- tap near a comet but not close enough (GO! lands you a short walk away) says so: "Walk up to the comet, then tap it!".
-- Auto Pick (SWING_SPEC section 11; SwingConfig.AutoPick): the server sends each auto tap first (GameEvent "AutoSwing",
-- { Id }) and lands it AutoPickLead later. Standing in reach and facing your block, you swing it (a real swing, quieter,
-- never moving you); tapping by hand, it rides on your next contact (TapFeedback.AutoRide); otherwise a frost pick
-- strikes your block (FrostPick). The final blow by Auto Pick is a finisher (the swing's or the frost pick's).
-- The backpack bar is hidden, so the pick can't be put away.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local GameConfig = require(ReplicatedStorage.GameConfig)
local MapConfig = require(ReplicatedStorage.MapConfig)
local SwingConfig = require(ReplicatedStorage.SwingConfig)
local SwingRules = require(ReplicatedStorage.SwingRules)
local UIKit = require(ReplicatedStorage.UIKit)
local CometView = require(script.Parent.CometView)
local FrostPick = require(script.Parent.FrostPick)
local IceBlocks = require(script.Parent.IceBlocks)
local Juice = require(script.Parent.Juice)
local PickSwing = require(script.Parent.PickSwing)
local Spotlight = require(script.Parent.Spotlight)
local SwingReach = require(script.Parent.SwingReach)
local SwingStreak = require(script.Parent.SwingStreak)
local TapFeedback = require(script.Parent.TapFeedback)
local Banners = require(script.Parent.Banners)

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("TapBatch") :: RemoteEvent
local cometRemote = ReplicatedStorage:WaitForChild("CometTap") :: RemoteEvent
local TAPS = GameConfig.Taps

local pending = 0
local seq = 0 -- the last batch's sequence number

-- Sends the taps counted since the last batch (TapBatch: the count, the batch's number, the streak's strike count).
local function flush()
	if pending <= 0 then
		return
	end
	local count = pending
	pending = 0
	seq += 1
	remote:FireServer(count, seq, SwingStreak.Claim())
	TapFeedback.Sent(seq)
	SwingStreak.Sent(seq)
end
local askedComet, askedAt = nil, 0 -- the comet this client last asked about, and when (one ask per comet; again after
-- a second if the server didn't answer: a request can be dropped while the character is still walking in)
-- The server's tap cap, mirrored here (TapService: MaxPerSecond, with BurstSeconds' worth in hand), checked at each
-- contact: a contact past it still chips the ice, but it isn't sent and shows no damage number (the server would ignore it).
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

-- Studio only: SwingContact fires at each of your contacts on your block (counted, reached, distance off the face), for
-- the swing checks and tools/record_swings.py.
local contactEvent: BindableEvent? = nil
if game:GetService("RunService"):IsStudio() then
	contactEvent = Instance.new("BindableEvent")
	contactEvent.Name = "SwingContact"
	contactEvent.Parent = script
end

-- The held tool's family and tier (an exclusive tool: its look tier, 19 or 20).
local function heldSwing(): (string?, number?)
	local tool = player.Character and player.Character:FindFirstChild(PickSwing.ToolName)
	if not tool then
		return nil, nil
	end
	local family = tool:GetAttribute("Family")
	local tier = tool:GetAttribute("Tier")
	return if type(family) == "string" then family else nil, if type(tier) == "number" then tier else nil
end

local rides = {} -- Auto Pick taps waiting to ride on your next contact: ids
local function rideOn(hit)
	for _, id in rides do
		TapFeedback.AutoRide(id, hit)
	end
	table.clear(rides)
end

-- A contact on your block: counted (the cap checked) only if the tool reached the ice. A counted one is a strike of the
-- Rhythm Streak (SwingStreak): its note, multiplier and Crescendo go with the hit.
local function onBlockContact(hit)
	local family, tier = heldSwing()
	local distance = SwingReach.Distance()
	local reached = distance == nil or SwingRules.Counts(distance, SwingRules.StrikeDistance(family, tier))
	local counted = reached and takeToken()
	if counted then
		pending += 1
		hit = hit or {}
		local strike = SwingStreak.Strike(tier, hit.Family or family)
		hit.Multiplier, hit.Note, hit.Crescendo, hit.Big = strike.Multiplier, strike.Note, strike.Crescendo, strike.Big
		hit.Step, hit.StepUp = strike.Step, strike.StepUp -- (the damage number's look: TapFeedback)
	end
	TapFeedback.Contact(hit, counted, reached)
	if reached and #rides > 0 then
		rideOn(hit)
	end
	if counted and hit and hit.Final then
		flush() -- (the final blow: sent at once, so the server's rescue comes back quickly)
	end
	if contactEvent then
		contactEvent:Fire(counted, reached, distance)
	end
end
local function onBlockStart(secondsToContact: number)
	SwingReach.Face(secondsToContact + SwingConfig.Reach.AutoRotateAfter)
end
local function swingAtBlock()
	PickSwing.Click(onBlockContact, onBlockStart, TapFeedback.FinalNext)
end

local tooFarAt = -math.huge
local dashSwing = nil -- a dash's swing, not started yet: { cancelled }
local queued = 0 -- clicks made during that dash, waiting for its swing (at most the swing buffer's size)
-- Auto Pick's tap shown by a swing or the frost pick: its contact counts as the server's (TapFeedback, hit.AutoId), never
-- in your batches or the Rhythm Streak.
local AUTO = SwingConfig.AutoPick
local function autoContact(id: number)
	return function(hit)
		hit = hit or {}
		hit.AutoId, hit.Db, hit.Multiplier = id, AUTO.Db, 1
		if hit.Family == nil then
			-- (the frost pick: the held tool's sounds, as every Auto Pick contact; the pick's with none in hand)
			local family, tier = heldSwing()
			hit.Family, hit.Tier = family or "Pick", tier or 1
		end
		TapFeedback.Contact(hit, true, true)
		if contactEvent then
			contactEvent:Fire(true, true, SwingReach.Distance(), if hit.Frost then "Frost" else "Auto")
		end
	end
end
local function frostStrike(id: number)
	local view = IceBlocks.View(player:GetAttribute("PlotIndex") or 0)
	if view and view.present and view.block then
		FrostPick.Strike(view.block, TapFeedback.FinalNext(), autoContact(id))
	end
end
-- Standing within reach of your block, facing it, tool in hand: Auto Pick's tap can be your own swing.
local function canSwingInPlace(): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local tool = character and character:FindFirstChild(PickSwing.ToolName)
	local view = IceBlocks.View(player:GetAttribute("PlotIndex") or 0)
	if not root or not tool or not view or not view.block or SwingReach.Moving() then
		return false
	end
	if (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude > SwingConfig.StanceWhenSlowerThan then
		return false
	end
	local family, tier = heldSwing()
	local distance = SwingReach.Distance()
	if not distance or not SwingRules.Counts(distance, SwingRules.StrikeDistance(family, tier)) then
		return false
	end
	local toBlock = (view.block.Position - root.Position) * Vector3.new(1, 0, 1)
	return toBlock.Magnitude > 0 and root.CFrame.LookVector:Dot(toBlock.Unit) >= AUTO.FaceDot
end
ReplicatedStorage:WaitForChild("GameEvent").OnClientEvent:Connect(function(kind, payload)
	if kind ~= "AutoSwing" or type(payload) ~= "table" or type(payload.Id) ~= "number" then
		return
	end
	local id = payload.Id
	if dashSwing or os.clock() - PickSwing.LastHandClick() < AUTO.RideWindow then
		-- (you're tapping: it rides on your next contact, or the frost pick shows it if none comes)
		table.insert(rides, id)
		task.delay(AUTO.RideWait, function()
			local index = table.find(rides, id)
			if index then
				table.remove(rides, index)
				frostStrike(id)
			end
		end)
	elseif canSwingInPlace() then
		PickSwing.Click(autoContact(id), nil, TapFeedback.FinalNext, { Auto = true })
	else
		frostStrike(id)
	end
end)

SwingReach.OnCancel(function()
	if dashSwing then
		dashSwing.cancelled = true
		dashSwing = nil
	end
	queued = 0
	PickSwing.ClearBuffer()
end)

local function tapBlock()
	local family, tier = heldSwing()
	local plan = SwingReach.Plan(family, tier)
	if plan.Action == "TooFar" then
		if os.clock() - tooFarAt > SwingConfig.Reach.TooFarToastEvery then
			tooFarAt = os.clock()
			Banners.Toast("Get closer to your ice!", "Blue")
		end
		return
	end
	if dashSwing then
		queued = math.min(queued + 1, SwingConfig.Rhythm.BufferSize)
		return
	end
	-- (walking: the swing happens where you are, and counts only if the tool reaches the ice)
	if (plan.Action == "Dash" or plan.Action == "StepBack") and not SwingReach.Moving() and not SwingReach.Steering() then
		local swing = { cancelled = false }
		dashSwing = swing
		SwingReach.Move(plan)
		-- the swing starts so its contact comes as the move ends
		task.delay(math.max(0, plan.Seconds - PickSwing.ContactDelay()), function()
			if swing.cancelled then
				return
			end
			dashSwing = nil
			swingAtBlock()
			for _ = 1, queued do
				swingAtBlock()
			end
			queued = 0
		end)
		return
	end
	swingAtBlock()
end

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
		local id = CometView.Standing()
		local ask = askedComet ~= id or os.clock() - askedAt > 1
		if ask then
			askedComet, askedAt = id, os.clock()
			cometRemote:FireServer()
		end
		PickSwing.Click(function()
			if ask then
				CometView.Hit()
			end
		end)
		return
	end
	-- the ripple shows on the click itself (Juice); the tap is counted at the swing's contact (a click with the swing
	-- buffer full is dropped: no swing, no tap)
	Juice.Ripple(screenPosition)
	tapBlock()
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
		flush()
	end
end)
