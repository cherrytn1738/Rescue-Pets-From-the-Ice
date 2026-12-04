--[[
RescueReveal (client): your own rescue's cutscene (docs/GAME_DESIGN.md, "The rescue moment"; numbers in RevealConfig).
When your block's HP reaches zero the ice holds on the mound (IceBlocks) while cracks of light spread over it, it
trembles harder and harder, the camera pushes in, a still beat; then it bursts (IceBlocks.Break: the kit's pre-cut
pieces, in slow motion for a Legendary or Mythic) and the creature comes out (RescueMoment) with "1 in X" over it
(RevealRules: the server works X out from the roll and sends it with the rescue; a small clover when luck raised it).

 - Every rarity has one; length and drama grow with rarity. Reduced effects: the Common scene, no camera move.
 - Tap, click or a gamepad button skips to the reveal. A window that opens ends it at once.
 - Display only: the server's rescue, rewards and next block never wait (the next block shows when it ends).
 - Order: nothing big draws over it (Banners.Hold): the rescue banner, the Book card and the toasts follow it.
 - The camera goes back exactly where it was (its type, subject, CFrame and field of view), on phones too.
 - Other players see your block shatter as usual: only your own plot plays it.
 - Studio: the client's Workspace attribute StudioRevealAt (seconds) pins the cutscene's clock (frame strips).

  RescueReveal.Start()                      hooks it into IceBlocks
  RescueReveal.LabelFor(creatureId) -> { OneIn, Lucky, Rarity, Size, HoldSeconds }?  (RescueMoment, at the break)
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Audio = require(ReplicatedStorage.Audio)
local CreatureConfig = require(ReplicatedStorage.CreatureConfig)
local IceLooks = require(ReplicatedStorage.IceLooks)
local RevealConfig = require(ReplicatedStorage.RevealConfig)
local UIKit = require(ReplicatedStorage.UIKit)
local Banners = require(script.Parent.Banners)
local ClientState = require(script.Parent.ClientState)
local Effects = require(script.Parent.Effects)
local IceBlocks = require(script.Parent.IceBlocks)

local RescueReveal = {}

local player = Players.LocalPlayer
local rescues = {} -- [creature id] = the latest Rescue payload for it ({ OneIn, OneInLucky, ... })
local labels = {} -- [creature id] = what RescueMoment shows over it, set at the break
local current = nil
-- (the Rescue event comes just before the block's attributes change: the banners are held from it, so the rescue banner
-- RescueMoment shows for the same event waits for the cutscene; released if no cutscene starts)
local earlyHold = nil
local EARLY_HOLD_SECONDS = 1.5

local SKIP_AFTER = 0.25 -- seconds before a tap can skip (the tap that broke the block mustn't)
local SKIP_TAIL = 1.4 -- seconds the reveal still shows after a skip
local CRACK_COLOUR = Color3.fromRGB(225, 245, 255)

local function sceneFor(rarity: string)
	if Effects.Reduced() then
		return RevealConfig.Scenes[RevealConfig.Reduced], true
	end
	return RevealConfig.Scenes[rarity] or RevealConfig.Scenes.Common, false
end

-- Glowing crack lines on the block's faces: a few thin Neon bars at random spots, added as the cracks spread.
local function addCrack(state)
	local block = state.view.block
	local size = block.Size
	local face = math.random(1, 4)
	local normal = ({ Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis })[face]
	local across = if math.abs(normal.X) > 0 then size.Z else size.X
	local out = (if math.abs(normal.X) > 0 then size.X else size.Z) / 2 + 0.05
	local at = normal * out + Vector3.new(0, (math.random() - 0.5) * size.Y * 0.8, 0)
	local side = Vector3.yAxis:Cross(normal)
	at += side * (math.random() - 0.5) * across * 0.8
	local angle = math.random() * math.pi
	local length = size.Y * (0.18 + math.random() * 0.2)
	for k = 0, 1 do -- (a crack is a jagged pair of segments)
		local bar = Instance.new("Part")
		bar.Name = "RevealCrack"
		bar.Anchored, bar.CanCollide, bar.CanQuery, bar.CanTouch, bar.CastShadow = true, false, false, false, false
		bar.Material = Enum.Material.Neon
		bar.Color = state.colour
		bar.Size = Vector3.new(0.14, length * (0.6 + k * 0.3), 0.08)
		local twist = angle + (k - 0.5) * 0.9
		local offset = (Vector3.yAxis * math.cos(twist) + side * math.sin(twist)) * length * 0.3 * (k * 2 - 1)
		bar.CFrame = block.CFrame * CFrame.lookAt(at + offset, at + offset + normal) * CFrame.Angles(0, 0, twist)
		bar.Parent = Effects.Folder()
		table.insert(state.cracks, { part = bar, local_ = block.CFrame:ToObjectSpace(bar.CFrame) })
	end
end

local function clearProps(state)
	for _, crack in state.cracks do
		crack.part:Destroy()
	end
	table.clear(state.cracks)
	if state.light then
		state.light:Destroy()
		state.light = nil
	end
end

local function restoreCamera(state)
	if state.camera then
		local camera = Workspace.CurrentCamera
		camera.CameraType = state.camera.type
		camera.CameraSubject = state.camera.subject
		camera.CFrame = state.camera.cframe
		camera.FieldOfView = state.camera.fov
		state.camera = nil
	end
end

local IS_STUDIO = RunService:IsStudio()
local function log(text: string)
	if IS_STUDIO then
		print("[Reveal] " .. text)
	end
end

local function finish(state, why: string?)
	if state.done then
		return
	end
	state.done = true
	log(string.format("%s ended at %.2f s (%s)", state.rarity, state.t, why or "done"))
	if not state.broken then
		state.broken = true
		IceBlocks.Break(state.view)
	end
	IceBlocks.Release(state.view)
	clearProps(state)
	restoreCamera(state)
	if state.connection then
		state.connection:Disconnect()
	end
	if state.input then
		state.input:Disconnect()
	end
	if state.held then
		state.held = false
		Banners.Release()
	end
	if current == state then
		current = nil
	end
end

local function burst(state)
	-- the break: the ice explodes (slow motion for the full cinematic), a flash of the rarity's glow
	state.broken = true
	log(string.format("%s burst at %.2f s%s", state.rarity, state.t, if state.skipped then " (skipped)" else ""))
	clearProps(state)
	local payload = rescues[state.creatureId]
	labels[state.creatureId] = {
		OneIn = payload and payload.OneIn,
		Lucky = payload and payload.OneInLucky == true,
		Rarity = state.rarity,
		Size = state.scene.OneInSize,
		HoldSeconds = math.max(0.6, state.ends - state.t),
	}
	local centre = state.view.block.Position
	IceBlocks.Break(state.view, if state.skipped or state.reduced then nil else state.scene.SlowMotion)
	if (state.scene.Light or 0) > 0 then
		local flash = Instance.new("Part")
		flash.Name = "RevealFlash"
		flash.Shape = Enum.PartType.Ball
		flash.Anchored, flash.CanCollide, flash.CanQuery, flash.CanTouch, flash.CastShadow = true, false, false, false, false
		flash.Material = Enum.Material.Neon
		flash.Color = state.colour
		flash.Transparency = 0.2
		flash.Size = Vector3.one * 2
		flash.CFrame = CFrame.new(centre)
		flash.Parent = Effects.Folder()
		local started = os.clock()
		local grow = state.view.block.Size.Y * (1.2 + state.scene.Light * 0.1)
		task.spawn(function()
			while flash.Parent and os.clock() - started < 0.6 do
				local share = (os.clock() - started) / 0.6
				flash.Size = Vector3.one * (2 + grow * share)
				flash.Transparency = 0.2 + 0.8 * share
				task.wait()
			end
			flash:Destroy()
		end)
	end
	if not state.reduced then
		Effects.Shake(0.4 + (state.scene.Light or 0) * 0.1, 0.4)
	end
end

local function step(state, dt: number)
	-- (Studio: the Workspace attribute StudioRevealAt, seconds, pins the cutscene's clock there, for frame-by-frame
	-- pictures; set on the client, never saved)
	local pinned = IS_STUDIO and Workspace:GetAttribute("StudioRevealAt")
	state.t = if type(pinned) == "number" then pinned else state.t + dt
	local scene, t = state.scene, state.t
	if UIKit.AnyWindowOpen() then
		finish(state, "a window opened") -- (a window opened: no camera moves behind it; straight to the end)
		return
	end
	if not state.broken then
		local quiet = scene.Break - scene.Freeze -- (the still beat before the break)
		local share = math.clamp(t / quiet, 0, 1)
		-- the block trembles harder and harder, then holds still for the beat
		state.shake = if t < quiet then (scene.Tremble / 2.5) * (0.25 + 0.75 * share ^ 1.6) else 0
		-- cracks of light spread
		while #state.cracks < math.floor(scene.Cracks * share) * 2 do
			addCrack(state)
		end
		local block = state.view.block
		for _, crack in state.cracks do
			crack.part.CFrame = block.CFrame * crack.local_
		end
		if state.light then
			state.light.Brightness = scene.Light * share ^ 2
			state.light.Range = block.Size.Y * (0.8 + share)
		end
		-- the rising crackle (faster as it goes), silence on the beat
		if t < quiet and t >= state.nextCrack then
			Audio.Play(if share > 0.6 then "Crack3" elseif share > 0.3 then "Crack2" else "Crack1", { Volume = 0.25 + 0.35 * share, Speed = 0.9 + 0.3 * share })
			state.nextCrack = t + math.max(0.12, 0.5 - 0.38 * share)
		end
		if t >= scene.Break then
			burst(state)
		end
	end
	-- the camera: in towards the block until the break, then back out to your own view for the reveal (the creature
	-- and its "1 in X" in sight, the flying pieces not in your face)
	if state.camera then
		local inward = 1 - (1 - math.clamp(t / scene.Break, 0, 1)) ^ 3
		local back = math.clamp((t - scene.Break) / 0.8, 0, 1)
		local push = scene.Push * inward * (1 - back * back * (3 - 2 * back))
		local from = state.camera.cframe
		local focus = state.view.block.Position + Vector3.new(0, state.view.block.Size.Y * 0.1, 0)
		local position = from.Position:Lerp(focus, push)
		local look = from.LookVector:Lerp((focus - from.Position).Unit, math.min(1, push * 2))
		Workspace.CurrentCamera.CFrame = CFrame.lookAt(position, position + look)
	end
	if t >= state.ends then
		finish(state)
	end
end

local function skip(state)
	if state.done or state.t < SKIP_AFTER then
		return
	end
	if not state.broken then
		state.skipped = true
		state.ends = state.t + SKIP_TAIL
		burst(state)
	else
		state.ends = math.min(state.ends, state.t + 0.4)
	end
	restoreCamera(state) -- (a skip gives the camera back at once)
end

local function begin(view, creatureId: string, rarity: string)
	if current then
		finish(current, "another began")
	end
	if UIKit.AnyWindowOpen() then
		log("not played: a window is open")
		if earlyHold then
			earlyHold = nil
			Banners.Release()
		end
		return nil -- (a window is open: the plain shatter)
	end
	local scene, reduced = sceneFor(rarity or "Common")
	local state = {
		view = view,
		creatureId = creatureId,
		rarity = rarity,
		scene = scene,
		reduced = reduced,
		t = 0,
		ends = scene.Seconds,
		shake = 0,
		cracks = {},
		nextCrack = 0,
		colour = if (scene.Light or 0) > 0 then (IceLooks.RarityColors[rarity] or CRACK_COLOUR) else CRACK_COLOUR,
	}
	if (scene.Light or 0) > 0 then
		local light = Instance.new("PointLight")
		light.Name = "RevealLight"
		light.Color = state.colour
		light.Brightness = 0
		light.Shadows = false
		light.Parent = view.block
		state.light = light
	end
	if scene.Push > 0 and not reduced then
		local camera = Workspace.CurrentCamera
		state.camera = { type = camera.CameraType, subject = camera.CameraSubject, cframe = camera.CFrame, fov = camera.FieldOfView }
		camera.CameraType = Enum.CameraType.Scriptable
	end
	if earlyHold then
		earlyHold = nil -- (the hold the Rescue event took is this cutscene's)
	else
		Banners.Hold()
	end
	state.held = true
	state.input = UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return -- (a press on a button: the HUD, a window opening; not a skip)
		end
		local kind = input.UserInputType
		if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch
			or (kind == Enum.UserInputType.Gamepad1 and (input.KeyCode == Enum.KeyCode.ButtonA or input.KeyCode == Enum.KeyCode.ButtonR2
				or input.KeyCode == Enum.KeyCode.ButtonX)) then
			skip(state)
		end
	end)
	state.connection = RunService.RenderStepped:Connect(function(dt)
		step(state, dt)
	end)
	current = state
	log(`{rarity} began ({scene.Seconds} s{if reduced then ", reduced" else ""})`)
	return state
end

function RescueReveal.LabelFor(creatureId: string)
	local label = labels[creatureId]
	labels[creatureId] = nil
	return label
end

-- Debug (the F2 menu's "Replay the reveal"): play a cutscene on your block now, as if it had broken. The block
-- isn't really broken: it comes back when the cutscene ends.
function RescueReveal.Replay(payload)
	local view = IceBlocks.View(player:GetAttribute("PlotIndex") or 0)
	if not view or not view.built or view.reveal then
		return
	end
	local creature = CreatureConfig.Get(payload.CreatureId)
	if not creature then
		return
	end
	rescues[creature.Id] = payload
	view.reveal = begin(view, creature.Id, creature.Rarity)
	if view.reveal then
		view.reveal.creatureId = creature.Id
		view.reveal.replay = true
	end
end

function RescueReveal.Start()
	ClientState.Event("Rescue", function(payload)
		if type(payload) == "table" and type(payload.CreatureId) == "string" then
			rescues[payload.CreatureId] = payload
			if not earlyHold and not UIKit.AnyWindowOpen() then
				Banners.Hold()
				local hold = {}
				earlyHold = hold
				task.delay(EARLY_HOLD_SECONDS, function()
					if earlyHold == hold then -- (no cutscene took it)
						earlyHold = nil
						Banners.Release()
					end
				end)
			end
		end
	end)
	ClientState.Event("RevealReplay", function(payload)
		if type(payload) == "table" then
			RescueReveal.Replay(payload)
		end
	end)
	IceBlocks.SetRevealer(function(view, creatureId: string, rarity: string)
		local state = begin(view, creatureId, rarity)
		if state then
			state.creatureId = creatureId
		end
		return state
	end)
end

return RescueReveal
