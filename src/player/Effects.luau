--[[
Effects (client): shared bits for world effects.
  Effects.Reduced()            the player's "reduced effects" setting (halves particles, no camera shake)
  Effects.Count(n)             n particles, halved with reduced effects
  Effects.Shake(strength, seconds)  a camera shake (skipped with reduced effects)
  Effects.Dip(depth, seconds)  the camera dips down and comes back up (a new layer; skipped with reduced effects)
  Effects.Nudge(depth, seconds, direction?, roll?)  a quick jolt along `direction` (camera space: +X right, +Y up,
                               +Z back; default down and back) with a roll kick of `roll` degrees, then back (a
                               swing's impact: fast in, eased out; skipped with reduced effects)
  Effects.Debris(props)        a short-lived loose part flying off (chips, shards, crystals)
  Effects.Flying(part)         a flying piece that fades out of the camera's way (IceLooks.PieceFade): near the camera,
                               or across a full reveal's silhouette (Effects.SetRevealFocus); Debris parts are flying
  Effects.SetRevealFocus(position?)  where a full reveal's camera looks (the broken block), nil when it ends
  Effects.Sound(name)          a sound effect from AudioConfig (quiet until the game has sound ids)
]]
local Debris = game:GetService("Debris")
local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")

local IceLooks = require(ReplicatedStorage.IceLooks)
local MapConfig = require(ReplicatedStorage.MapConfig)
local UIKit = require(ReplicatedStorage.UIKit)
local ClientState = require(script.Parent.ClientState)

local Effects = {}

local shakeUntil, shakeStrength = 0, 0
local folder

function Effects.Reduced(): boolean
	local data = ClientState.Data()
	return data ~= nil and data.Settings ~= nil and data.Settings.ReducedEffects == true
end

function Effects.Count(n: number): number
	return if Effects.Reduced() then math.max(1, math.floor(n / 2)) else n
end

function Effects.Shake(strength: number, seconds: number)
	if Effects.Reduced() then
		return
	end
	shakeStrength = math.max(if os.clock() < shakeUntil then shakeStrength else 0, strength)
	shakeUntil = math.max(shakeUntil, os.clock() + seconds)
end

local nudgeStart, nudgeSeconds, nudgeDepth = 0, 0, 0
local nudgeDirection, nudgeRoll = Vector3.new(0, -1, 0.5), 0
local NUDGE_PEAK = 0.25 -- (the share of the nudge spent getting there: a kick, then an eased return)
function Effects.Nudge(depth: number, seconds: number, direction: Vector3?, roll: number?)
	if Effects.Reduced() then
		return
	end
	nudgeStart, nudgeSeconds, nudgeDepth = os.clock(), seconds, depth
	nudgeDirection = direction or Vector3.new(0, -1, 0.5)
	nudgeRoll = roll or 0
end

-- The finisher's field-of-view punch (SwingConfig.Finisher.Fov): the view narrows by `degrees` at once and eases back
-- over `seconds`, a quick zoom-in on the final blow. Applied and taken off like the nudge (below).
local fovStart, fovSeconds, fovDegrees = 0, 0, 0
function Effects.FovPunch(degrees: number, seconds: number)
	if Effects.Reduced() or degrees <= 0 or seconds <= 0 then
		return
	end
	fovStart, fovSeconds, fovDegrees = os.clock(), seconds, degrees
end

local dipStart, dipSeconds, dipDepth = 0, 0, 0
function Effects.Dip(depth: number, seconds: number)
	if Effects.Reduced() then
		return
	end
	dipStart, dipSeconds, dipDepth = os.clock(), seconds, depth
end

function Effects.Folder(): Folder
	if not folder or not folder.Parent then
		folder = Workspace:FindFirstChild("ClientEffects") or Instance.new("Folder")
		folder.Name = "ClientEffects"
		folder.Parent = Workspace
	end
	return folder
end

-- props: Size, CFrame, Color, Material, Transparency, Velocity, Spin, Life, Shape
-- A flying piece's collision group: it passes through the ring round the ice (MapConfig.BlockRing) but still
-- bounces on the ground. (The group is registered by the server; until it replicates the piece stays Default.)
function Effects.DebrisGroup(part: BasePart)
	local group = MapConfig.BlockRing.DebrisGroup
	if PhysicsService:IsCollisionGroupRegistered(group) then
		part.CollisionGroup = group
	end
end

-- Flying pieces fade out of the camera's way (a zoomed-in reveal sent dark slabs of a deep layer's ice past the lens).
local FADE = IceLooks.PieceFade
local flying = {} -- [part] = its fade now (0..1)
local revealFocus = nil
local fadeConnection = nil

function Effects.SetRevealFocus(position: Vector3?)
	revealFocus = position
end

-- The full reveal's card on screen (its silhouette), in viewport pixels: min, max; nil when no reveal is up.
local function revealCard(): (Vector2?, Vector2?)
	local gui = Players.LocalPlayer and Players.LocalPlayer.PlayerGui:FindFirstChild("RouletteReveal")
	local card = gui and gui:FindFirstChild("Card")
	if not card or not card:IsA("GuiObject") then
		return nil, nil
	end
	local offset = if gui.IgnoreGuiInset then Vector2.zero else Vector2.new(0, GuiService:GetGuiInset().Y)
	local low = card.AbsolutePosition + offset
	return low, low + card.AbsoluteSize
end

local function fadeFrame(dt: number)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local eye = camera.CFrame.Position
	local low, high = nil, nil
	local focusDepth = nil
	if revealFocus then
		low, high = revealCard()
		focusDepth = (revealFocus - eye).Magnitude * FADE.CrossDepth
	end
	local any = false
	local pixelsPerStud = camera.ViewportSize.Y / 2 / math.tan(math.rad(camera.FieldOfView / 2)) -- (at one stud's depth)
	for part, fade in flying do
		if not part.Parent then
			flying[part] = nil
			continue
		end
		any = true
		local reach = part.Size.Magnitude * 0.5
		local away = (part.Position - eye).Magnitude - reach
		local want = math.clamp((FADE.Near + FADE.Soft - away) / FADE.Soft, 0, 1)
		if want < 1 then
			local point = camera:WorldToViewportPoint(part.Position)
			if point.Z > 0 then
				local radius = reach * pixelsPerStud / point.Z -- (how big it is drawn, in pixels)
				if radius > FADE.Big * camera.ViewportSize.Y then
					want = 1 -- a slab right in front of the lens
				elseif low and focusDepth and point.Z - reach < focusDepth then
					-- any of it over the silhouette's card, nearer than the block
					local nearestX = math.clamp(point.X, low.X, high.X)
					local nearestY = math.clamp(point.Y, low.Y, high.Y)
					if (point.X - nearestX) ^ 2 + (point.Y - nearestY) ^ 2 <= radius * radius then
						want = 1
					end
				end
			end
		end
		local speed = if want > fade then FADE.InSpeed else FADE.OutSpeed
		local now = fade + (want - fade) * math.min(1, dt * speed)
		if math.abs(now - fade) > 0.005 or (want == 0 and fade ~= 0) then
			now = if now < 0.01 then 0 elseif now > 0.99 then 1 else now
			flying[part] = now
			part.LocalTransparencyModifier = now
		end
	end
	if not any and fadeConnection then
		fadeConnection:Disconnect()
		fadeConnection = nil
	end
end

function Effects.Flying(part: BasePart)
	flying[part] = 0
	if not fadeConnection then
		fadeConnection = RunService.RenderStepped:Connect(fadeFrame)
	end
end

function Effects.Debris(props)
	local part = Instance.new("Part")
	part.Size = props.Size or Vector3.one * 0.6
	part.CFrame = props.CFrame
	part.Color = props.Color or Color3.new(1, 1, 1)
	part.Material = props.Material or Enum.Material.Ice
	part.Transparency = props.Transparency or 0
	part.CanCollide = props.CanCollide == true
	part.CanQuery, part.CanTouch = false, false
	if part.CanCollide then
		Effects.DebrisGroup(part) -- (flies through the invisible ring round the ice)
	end
	part.CastShadow = false
	if props.Shape then
		part.Shape = props.Shape
	end
	part.AssemblyLinearVelocity = props.Velocity or Vector3.zero
	part.AssemblyAngularVelocity = props.Spin or Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 12
	part.Parent = Effects.Folder()
	Debris:AddItem(part, props.Life or 1.2)
	Effects.Flying(part)
	return part
end

function Effects.Sound(name: string)
	pcall(UIKit.PlaySound, name)
end

-- The dip, nudge and shake are an offset put on the camera after Roblox's camera has placed it, and taken off again
-- before its next update. Roblox's camera reads its pitch back from camera.CFrame every frame, so an offset left on
-- would build up frame after frame: a new layer's dip (-6 degrees at its deepest) used to tip the camera until it
-- looked straight down at the ground.
local applied = CFrame.identity -- (the offset on the camera now)
local appliedFov = 0 -- (the FOV punch's degrees taken off the camera now)
RunService:BindToRenderStep("IceShakeUndo", Enum.RenderPriority.Camera.Value - 1, function()
	if applied ~= CFrame.identity then
		local camera = Workspace.CurrentCamera
		camera.CFrame = camera.CFrame * applied:Inverse()
		applied = CFrame.identity
	end
	if appliedFov ~= 0 then
		local camera = Workspace.CurrentCamera
		camera.FieldOfView += appliedFov
		appliedFov = 0
	end
end)
RunService:BindToRenderStep("IceShake", Enum.RenderPriority.Camera.Value + 1, function()
	local now = os.clock()
	if now - fovStart < fovSeconds then
		local t = (now - fovStart) / fovSeconds
		local punch = fovDegrees * (1 - t) * (1 - t) -- (narrowest at once, eased back)
		local camera = Workspace.CurrentCamera
		punch = math.min(punch, camera.FieldOfView - 1)
		camera.FieldOfView -= punch
		appliedFov = punch
	end
	local offset = CFrame.identity
	if now - dipStart < dipSeconds then
		local share = math.sin(math.pi * (now - dipStart) / dipSeconds) -- down and back up
		offset *= CFrame.new(0, -dipDepth * share, 0) * CFrame.Angles(math.rad(-6 * share), 0, 0)
	end
	if now - nudgeStart < nudgeSeconds then
		local t = (now - nudgeStart) / nudgeSeconds
		local share = if t < NUDGE_PEAK then math.sin(math.pi / 2 * t / NUDGE_PEAK)
			else math.cos(math.pi / 2 * (t - NUDGE_PEAK) / (1 - NUDGE_PEAK))
		offset *= CFrame.new(nudgeDirection * nudgeDepth * share) * CFrame.Angles(0, 0, math.rad(nudgeRoll * share))
	end
	if now < shakeUntil then
		local fade = math.clamp((shakeUntil - now) / 0.4, 0, 1)
		local s = shakeStrength * fade
		offset *= CFrame.new((math.random() - 0.5) * s, (math.random() - 0.5) * s, 0)
			* CFrame.Angles(0, 0, math.rad((math.random() - 0.5) * s * 2))
	end
	if offset ~= CFrame.identity then
		local camera = Workspace.CurrentCamera
		camera.CFrame = camera.CFrame * offset
		applied = offset
	end
end)

return Effects
