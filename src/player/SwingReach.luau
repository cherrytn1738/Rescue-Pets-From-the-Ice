--[[
SwingReach (client): the reach before a swing, so the tool really reaches the ice (store-assets/visual-review/swings/
SWING_SPEC.md, section 6; settings SwingConfig.Reach, rules SwingRules). Your own character only: its movement
replicates as movement.

 * SwingReach.Plan(family, tier) -> plan   what a click does from where you stand: { Action = "Swing" (in reach),
                                          "Dash" (in to the strike distance), "StepBack" (too close), "TooFar" or "None"
                                          (no plot or character: swing anyway), Distance (off the block's face),
                                          Strike, Target (where a move ends), Speed, Seconds (the move's length) }
 * SwingReach.Move(plan, onArrive)        the dash in or the step back: straight to plan.Target, eased in and out,
                                          facing the block; onArrive() when it ends. Any move input (keys, thumbstick,
                                          jump) cancels it, and the OnCancel callbacks run (the clicks waiting drop).
 * SwingReach.Moving() -> boolean
 * SwingReach.Steering() -> boolean      is the player walking (move input)? Then a click swings where they are: a dash
                                          would only be cancelled by their own input
 * SwingReach.Face(holdSeconds)            turns you to face the nearest point of your block over TurnSeconds (eased
                                          out); AutoRotate stays off for holdSeconds (until contact + AutoRotateAfter),
                                          so walking while swinging strafes
 * SwingReach.Distance() -> number?       how far you stand from your block's face (nil: no plot or character)
 * SwingReach.OnCancel(callback)
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local BlockRules = require(ReplicatedStorage.BlockRules)
local IceLooks = require(ReplicatedStorage.IceLooks)
local MapConfig = require(ReplicatedStorage.MapConfig)
local SwingConfig = require(ReplicatedStorage.SwingConfig)
local SwingRules = require(ReplicatedStorage.SwingRules)

local SwingReach = {}

local REACH = SwingConfig.Reach
local FLAT = Vector3.new(1, 0, 1)
local player = Players.LocalPlayer
local cancelListeners = {}
local moving = nil -- the move in progress: { connection, velocity, onArrive }
local holdUntil = 0 -- AutoRotate stays off until then (os.clock), and while moving
local turning = nil -- the turn in progress: PreRender connection

local function body()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if root and root:IsA("BasePart") and humanoid and humanoid.Health > 0 then
		return root, humanoid
	end
	return nil, nil
end

-- Your block: its base (the mound's top, the plot's axes) and half its footprint, as the server works it out
-- (PlotService.BlockDistance).
local function block(): (CFrame?, number)
	local index = player:GetAttribute("PlotIndex")
	if type(index) ~= "number" then
		return nil, 0
	end
	local level = player:GetAttribute("BlockLevel")
	local half = BlockRules.Height(if type(level) == "number" then level else 1) * IceLooks.BlockWidthShare / 2
	return MapConfig.BlockBase(index), half
end

function SwingReach.Distance(): number?
	local base, half = block()
	local root = body()
	if not base or not root then
		return nil
	end
	return SwingRules.FaceDistance(base:PointToObjectSpace(root.Position), half, half)
end

-- The nearest point of the block's footprint to a world position (at that position's height).
local function nearestPoint(base: CFrame, half: number, position: Vector3): Vector3
	local offset = base:PointToObjectSpace(position)
	local inside = Vector3.new(math.clamp(offset.X, -half, half), offset.Y, math.clamp(offset.Z, -half, half))
	return base:PointToWorldSpace(inside)
end

function SwingReach.Plan(family: string?, tier: number?)
	local base, half = block()
	local root = body()
	local strike = SwingRules.StrikeDistance(family, tier)
	if not base or not root then
		return { Action = "None", Strike = strike }
	end
	local offset = base:PointToObjectSpace(root.Position)
	local distance = SwingRules.FaceDistance(offset, half, half)
	local plan = { Action = SwingRules.ReachAction(distance, strike), Distance = distance, Strike = strike }
	if plan.Action == "Dash" then
		local camera = Workspace.CurrentCamera
		local toward = base:VectorToObjectSpace(camera.CFrame.Position - base.Position) * FLAT
		local spot = SwingRules.DashTarget(offset, toward, half, half, strike)
		plan.Target = base:PointToWorldSpace(Vector3.new(spot.X, offset.Y, spot.Z))
		plan.Speed = REACH.DashSpeed
	elseif plan.Action == "StepBack" then
		-- straight out from the nearest point of the face, to the strike distance
		local near = base:PointToObjectSpace(nearestPoint(base, half, root.Position))
		local out = (offset - near) * FLAT
		out = if out.Magnitude > 1e-3 then out.Unit else Vector3.zAxis
		local spot = near * FLAT + out * strike
		plan.Target = base:PointToWorldSpace(Vector3.new(spot.X, offset.Y, spot.Z))
		local length = ((plan.Target - root.Position) * FLAT).Magnitude
		plan.Speed = math.max(length / math.max(REACH.StepBackSeconds - REACH.DashEase, 0.03), 1)
	end
	if plan.Target then
		local length = ((plan.Target - root.Position) * FLAT).Magnitude
		plan.Seconds = SwingRules.DashSeconds(length, plan.Speed, REACH.DashEase)
	end
	return plan
end

-- Turns the root to face `point` (yaw only) by `alpha` of the way.
local function turnToward(root: BasePart, point: Vector3, alpha: number)
	local look = (point - root.Position) * FLAT
	if look.Magnitude < 1e-3 then
		return
	end
	local current = root.CFrame.LookVector * FLAT
	local from = math.atan2(-current.X, -current.Z)
	local to = math.atan2(-look.X, -look.Z)
	local delta = (to - from + math.pi) % (2 * math.pi) - math.pi
	root.CFrame = CFrame.new(root.Position) * CFrame.Angles(0, from + delta * alpha, 0)
end

local function endTurn()
	if turning then
		turning:Disconnect()
		turning = nil
	end
end

-- AutoRotate back on once the last hold is over and no move is under way.
local function releaseLater(seconds: number)
	task.delay(seconds, function()
		local _, humanoid = body()
		if humanoid and not moving and os.clock() >= holdUntil - 1e-3 then
			humanoid.AutoRotate = true
		end
	end)
end

function SwingReach.Face(holdSeconds: number)
	local base, half = block()
	local root, humanoid = body()
	if not base or not root or not humanoid then
		return
	end
	holdUntil = math.max(holdUntil, os.clock() + holdSeconds)
	humanoid.AutoRotate = false
	endTurn()
	local started = os.clock()
	local lastAlpha = 0
	turning = RunService.PreRender:Connect(function()
		local t = math.min(1, (os.clock() - started) / REACH.TurnSeconds)
		local eased = 1 - (1 - t) ^ 3 -- (ease out)
		-- each frame turns the rest of the way by the share of what's left
		local step = if lastAlpha >= 1 then 1 else (eased - lastAlpha) / (1 - lastAlpha)
		lastAlpha = eased
		if root.Parent then
			turnToward(root, nearestPoint(base, half, root.Position), math.clamp(step, 0, 1))
		end
		if t >= 1 then
			endTurn()
		end
	end)
	releaseLater(holdSeconds)
end

local function stopMove(arrived: boolean)
	local move = moving
	if not move then
		return
	end
	moving = nil
	move.connection:Disconnect()
	move.velocity:Destroy()
	local root, humanoid = body()
	if root then
		local v = root.AssemblyLinearVelocity
		root.AssemblyLinearVelocity = Vector3.new(0, v.Y, 0) -- (no slide past the spot)
	end
	releaseLater(math.max(0, holdUntil - os.clock()))
	if arrived then
		if move.onArrive then
			task.spawn(move.onArrive)
		end
	else
		holdUntil = 0
		if humanoid then
			humanoid.AutoRotate = true
		end
		for _, callback in cancelListeners do
			task.spawn(callback)
		end
	end
end

function SwingReach.Moving(): boolean
	return moving ~= nil
end

function SwingReach.Steering(): boolean
	local _, humanoid = body()
	return humanoid ~= nil and humanoid.MoveDirection.Magnitude > 0.1
end

function SwingReach.Move(plan, onArrive: (() -> ())?)
	stopMove(false)
	local root, humanoid = body()
	local base, half = block()
	if not root or not humanoid or not base or not plan.Target then
		if onArrive then
			task.spawn(onArrive)
		end
		return
	end
	local start = root.Position
	local path = (plan.Target - start) * FLAT
	local length = path.Magnitude
	local direction = if length > 1e-3 then path.Unit else Vector3.zero
	local attachment = root:FindFirstChild("RootAttachment") or root:FindFirstChildWhichIsA("Attachment")
	if not attachment then
		attachment = Instance.new("Attachment")
		attachment.Name = "SwingReachAttachment"
		attachment.Parent = root
	end
	local velocity = Instance.new("LinearVelocity")
	velocity.Name = "SwingReachDash"
	velocity.Attachment0 = attachment
	velocity.RelativeTo = Enum.ActuatorRelativeTo.World
	velocity.ForceLimitMode = Enum.ForceLimitMode.PerAxis
	velocity.MaxAxesForce = Vector3.new(1, 0, 1) * 1e6 -- (sideways only: gravity and the ground keep the height)
	velocity.VectorVelocity = Vector3.zero
	velocity.Parent = root
	humanoid.AutoRotate = false
	local started = os.clock()
	local total = SwingRules.DashSeconds(length, plan.Speed, REACH.DashEase)
	local move = { velocity = velocity, onArrive = onArrive }
	moving = move
	move.connection = RunService.Heartbeat:Connect(function()
		if moving ~= move then
			return
		end
		if not root.Parent or humanoid.Health <= 0 then
			stopMove(false)
			return
		end
		-- any move input or a jump cancels it
		if humanoid.MoveDirection.Magnitude > 0.1 or humanoid.Jump then
			stopMove(false)
			return
		end
		local t = os.clock() - started
		if t >= total then
			stopMove(true)
			return
		end
		-- the eased speed, steered back onto the path (where it should be by now)
		local should = start + direction * SwingRules.DashTravel(t, length, plan.Speed, REACH.DashEase)
		local off = (should - root.Position) * FLAT
		velocity.VectorVelocity = direction * SwingRules.DashSpeed(t, length, plan.Speed, REACH.DashEase) + off * 12
		turnToward(root, nearestPoint(base, half, root.Position), 0.5)
	end)
end

function SwingReach.OnCancel(callback: () -> ())
	table.insert(cancelListeners, callback)
end

player.CharacterAdded:Connect(function()
	if moving then
		stopMove(false)
	end
	endTurn()
end)

return SwingReach
