--[[
TapFeedback (client): what your tap on the ice shows, at your swing's contact, not on the click (contact first:
store-assets/visual-review/swings/SWING_SPEC.md, section 3; docs/GAME_DESIGN.md, "Every hit"). PickSwing calls
TapInput's contact, which calls TapFeedback.Contact(hit, counted):
 * in the world: the block shudders and squashes (holding the squash through the swing's hit-stop), a glint flashes,
   and as the hit-stop ends ice chips, crystal bits and your tool's sparks burst out of the point your tool's tip
   strikes (its Tip snapped to the block's surface: TapFeedback.ContactPoint), along the face's normal and towards the
   camera, a little faster for the wait (SwingConfig.HitStop.ChipBoost; EffectsConfig.TapChips, from a small pool of
   parts this script moves itself);
 * the swing's sounds at contact (SwingSounds.Contact: the family's impact, the body thump, the note (the streak's) or
   the chord, the sparkle; SWING_SPEC section 13); until they're uploaded, today's tap sound, capped (AudioConfig.Rules.Tap,
   SoundRules.TapLimiter) so an autoclicker can't stack dozens, a fast streak lifting its pitch a little;
 * at the hit on screen (EffectsConfig.ClickBurst): a small white flash with short streaks shooting out (the streaks
   are left out with reduced effects), and the hit's damage number (EffectsConfig.DamageNumbers) popping out of the
   contact point with a little jiggle, floating up and fading: the hit's real damage to the ice (SwingRules.HitDamage:
   the TapDamage attribute times its streak multiplier), short like the HP bar ("1.2K"); a little bigger up the
   streak's notes, a bigger pop on a step up, the Crescendo's big with its "x3", the finisher's the biggest, Auto
   Pick's smaller and dimmer (SwingRules.DamageLook); each of yours the next colour round the rainbow (its click's
   hue: Juice.TakeHue, SwingConfig.Juice.Rainbow), drifting on as it floats up, the Crescendo's shimmering through the
   whole rainbow over a gold outline inside the dark one. With the juice on they fall (SwingConfig.Juice.Fall,
   JuiceRules.FallOffset): tilted, kicked up with a sideways drift, then down under gravity off the bottom of the
   screen, spinning slowly and fading only near the end (the Crescendo's bigger, hanging a moment, falling slower);
   with reduced effects or the juice off they rise and fade in place. At most MaxShown at once (falling:
   JuiceRules.FallCap, fewer on a phone; a new one fades the oldest), never over the block's bar, the streak meter or
   the chips (TapFeedback.SetHudFloor: HUD.client); this screen sits under the HUD's and every window's, and the
   numbers never take a click;
 * predicted HP (section 10): each counted contact's damage (the server's TapDamage attribute, times the Rhythm
   Streak's multiplier: hit.Multiplier) goes in the ledger (SwingRules.Ledger) until the server counts its batch
   (TapSeq); IceBlocks shows your block's HP and crack stages with it (view.shownHp, view.shownStage), and the HUD's bar
   too. The streak's Crescendo (hit.Crescendo) adds the gold ring, the tool's flash and the gold "x3" (Crescendo). A
   strike that will break the block (SwingRules.FinalBlow, its multiplied damage) resolves the streak (the chord:
   SwingStreak.Resolve) and, with room for the creature, splits the block (IceBlocks.FinalBurst: the crack
   burst, held until the server's rescue); hit.Final tells TapInput to send the batch at once.
 * TapFeedback.FinalNext() -> boolean: whether the swing starting now should be the finisher (PickSwing; section 10):
   its contact is predicted to break your block (SwingRules.FinisherNext: the next strike's damage with the streak's
   next multiplier, the plot's AwaitTap, room for the creature: PetRules.Admit), and no burst is waiting already.
The number is what the server applies: each batch's answer carries its real per-hit damages (the TapHits attribute,
before TapSeq; Auto Pick's AutoHit before AutoSeq), and a number still on screen that differs takes the server's. The
client never sends an amount: it only counts taps. (Crystals aren't shown here: the counter pulses as they come in.)
Auto Pick (section 11): the server sends each auto tap before it lands it (TapInput): its contact comes here with
hit.AutoId (a real swing's or the frost pick's), or TapFeedback.AutoRide(id, hit) adds it to your own contact (an extra
chip burst, a tick and its number); its damage is predicted (the ledger's Expect) until the server's AutoSeq passes it.
hit.Db: the sounds that much quieter (Auto Pick's swing: SwingConfig.AutoPick.Db). Bursts and numbers come from small
pools driven by one per-frame update, so fast tapping stays cheap.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Audio = require(ReplicatedStorage.Audio)
local AudioConfig = require(ReplicatedStorage.AudioConfig)
local EconomyRules = require(ReplicatedStorage.EconomyRules)
local EffectsConfig = require(ReplicatedStorage.EffectsConfig)
local IceLooks = require(ReplicatedStorage.IceLooks)
local JuiceRules = require(ReplicatedStorage.JuiceRules)
local NumberFormat = require(ReplicatedStorage.NumberFormat)
local PetRules = require(ReplicatedStorage.PetRules)
local SoundRules = require(ReplicatedStorage.SoundRules)
local SwingConfig = require(ReplicatedStorage.SwingConfig)
local SwingRules = require(ReplicatedStorage.SwingRules)
local UIKit = require(ReplicatedStorage.UIKit)
local UITheme = require(ReplicatedStorage.UITheme)
local UpgradeConfig = require(ReplicatedStorage.UpgradeConfig)
local ClientState = require(script.Parent.ClientState)
local SwingSounds = require(script.Parent.SwingSounds)
local SwingStreak = require(script.Parent.SwingStreak)
local Crescendo = require(script.Parent.Crescendo)
local Effects = require(script.Parent.Effects)
local IceBlocks = require(script.Parent.IceBlocks)
local Juice = require(script.Parent.Juice)
local ToolFX = require(script.Parent.ToolFX)

local TapFeedback = {}

local player = Players.LocalPlayer
local SETTINGS = EffectsConfig.ClickBurst
local WHITE = Color3.new(1, 1, 1)
local gui

-- (IgnoreGuiInset off: the same coordinates as an InputObject's Position and Camera:WorldToScreenPoint)
local function screen()
	if gui and gui.Parent then
		return gui
	end
	gui = Instance.new("ScreenGui")
	gui.Name = "TapFeedback"
	gui.IgnoreGuiInset = false
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 3
	gui.Parent = player:WaitForChild("PlayerGui")
	return gui
end

-- One tap's damage, after every multiplier: the server's figure (TapDamage), or this client's estimate until it arrives.
function TapFeedback.TapDamage(): number
	local value = player:GetAttribute("TapDamage")
	if type(value) == "number" and value == value then
		return value
	end
	local data = ClientState.Data()
	if not data then
		return 0
	end
	local ok, estimate = pcall(function()
		return EconomyRules.TapDamage(data) * EconomyRules.DamageMultiplier(data)
	end)
	return if ok then estimate else 0
end

-- Your crystal and spark colours (ice upgrades, tool tier), your tool family's impact (SwingConfig: a hammer's
-- chunkier burst, a sword's extra sparks), more and bigger chips by the tier's weight (SwingRules.Curve), and your
-- tool's tier.
local function colours(): (Color3, Color3, { Chips: number, ChipSize: number, Sparks: number }, number)
	local data = ClientState.Data()
	if not data then
		return IceLooks.CrystalColour(0), IceLooks.ToolSparks[1], SwingConfig.Family("Pick").Impact, 1
	end
	local tier = EconomyRules.ToolLookTier(data) -- (an exclusive tool: its own look, 19 or 20, a little past tier 18's weight)
	local tool = UpgradeConfig.ToolLook(tier)
	local impact = SwingConfig.Swing(tool and tool.Family, tier).Impact
	local curve = SwingRules.Curve(tier)
	return IceLooks.CrystalColour(EconomyRules.IceTiersTotal(data)), IceLooks.ToolSparks[tier] or IceLooks.ToolSparks[1],
		{ Chips = impact.Chips * curve.ChipCount, ChipSize = impact.ChipSize * curve.ChipSize, Sparks = impact.Sparks * curve.ChipCount }, tier
end

-- Ice chips, crystal bits and pick sparks out of the spot you hit ---------------------------------------------

local CHIPS = EffectsConfig.TapChips
local pieces = {} -- the pool: { part, kind, position, velocity, spin, turn, born, life }
local nextPiece = 1
local PARKED = CFrame.new(0, -10000, 0)

local function newPiece()
	local part = Instance.new("Part")
	part.Name = "TapChip"
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
	part.CastShadow = false
	part.CFrame = PARKED
	part.Parent = Effects.Folder()
	return { part = part, born = nil }
end

local function emit(kind: string, at: Vector3, velocity: Vector3, size: Vector3, color: Color3, material: Enum.Material, life: number?)
	if #pieces < CHIPS.MaxParts then
		table.insert(pieces, newPiece())
	end
	local piece = pieces[nextPiece] or pieces[1]
	nextPiece = (nextPiece % CHIPS.MaxParts) + 1
	local part = piece.part
	if not part.Parent then
		part.Parent = Effects.Folder()
	end
	part.Size, part.Color, part.Material, part.Transparency = size, color, material, 0
	piece.kind, piece.position, piece.velocity = kind, at, velocity
	part.LocalTransparencyModifier = 0 -- (a shard faded near the camera: back for the next piece)
	piece.turn = CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6)
	piece.spin = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 14
	piece.born, piece.life = os.clock(), life or CHIPS.Life[kind] or 0.6
end

-- Moves every live piece (one BulkMoveTo a frame) and parks the finished ones.
local movedParts, movedFrames = {}, {}
RunService.RenderStepped:Connect(function(dt)
	table.clear(movedParts)
	table.clear(movedFrames)
	local now = os.clock()
	local camera = workspace.CurrentCamera
	for _, piece in pieces do
		if piece.born then
			local age = now - piece.born
			local part = piece.part
			if age >= piece.life then
				piece.born = nil
				table.insert(movedParts, part)
				table.insert(movedFrames, PARKED)
			else
				local gravity = if piece.kind == "Spark" then CHIPS.Gravity * 0.25 else CHIPS.Gravity
				piece.velocity -= Vector3.new(0, gravity * dt, 0)
				piece.position += piece.velocity * dt
				local frame
				if piece.kind == "Spark" then
					local v = piece.velocity
					frame = CFrame.lookAt(piece.position, piece.position + (if v.Magnitude > 0.01 then v else Vector3.yAxis))
				else
					piece.turn *= CFrame.Angles(piece.spin.X * dt, piece.spin.Y * dt, piece.spin.Z * dt)
					frame = CFrame.new(piece.position) * piece.turn
				end
				local fadeFrom = piece.life * 0.6
				part.Transparency = if age > fadeFrom then (age - fadeFrom) / (piece.life - fadeFrom) else 0
				if piece.kind == "Shard" then
					-- (they fly at the camera: each fades as it comes near, never a slab of ice over the view)
					local near = SwingConfig.Juice.Shards.Near
					local distance = (piece.position - camera.CFrame.Position).Magnitude
					part.LocalTransparencyModifier = math.clamp(1 - (distance - near * 0.5) / (near * 0.5), 0, 1)
				end
				table.insert(movedParts, part)
				table.insert(movedFrames, frame)
			end
		end
	end
	if #movedParts > 0 then
		workspace:BulkMoveTo(movedParts, movedFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end)

-- Where a tap strikes the block, and that face's outward normal. A click or touch: where its ray meets the block;
-- a miss (a counted tap anywhere in the plot): the nearest point on the face towards the camera. A gamepad (no
-- point): the middle of that face.
function TapFeedback.StrikePoint(block: BasePart, screenPosition: Vector2?): (Vector3, Vector3)
	local camera = workspace.CurrentCamera
	local cf, half = block.CFrame, block.Size / 2
	local eye = cf:PointToObjectSpace(camera.CFrame.Position)
	-- the face towards the camera: the axis the camera is furthest outside of (relative to the block's size)
	local axes = { Vector3.xAxis, Vector3.yAxis, Vector3.zAxis }
	local best, bestRatio = 1, -math.huge
	for i, axis in axes do
		local ratio = math.abs(eye:Dot(axis)) / math.max(half:Dot(axis), 0.01)
		if ratio > bestRatio then
			best, bestRatio = i, ratio
		end
	end
	local localNormal = axes[best] * (if eye:Dot(axes[best]) >= 0 then 1 else -1)
	local normal = cf:VectorToWorldSpace(localNormal)
	local centre = cf:PointToWorldSpace(localNormal * half)
	if not screenPosition then
		return centre, normal
	end
	local ray = camera:ScreenPointToRay(screenPosition.X, screenPosition.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { block }
	local hit = workspace:Raycast(ray.Origin, ray.Direction * 1000, params)
	if hit then
		return hit.Position, hit.Normal
	end
	-- missed: where the ray crosses the face's plane, kept inside the face
	local facing = ray.Direction:Dot(normal)
	if facing >= -1e-3 then
		return centre, normal
	end
	local t = (centre - ray.Origin):Dot(normal) / facing
	local onPlane = cf:PointToObjectSpace(ray.Origin + ray.Direction * t)
	local inside = Vector3.new(
		if best == 1 then localNormal.X * half.X else math.clamp(onPlane.X, -half.X * 0.95, half.X * 0.95),
		if best == 2 then localNormal.Y * half.Y else math.clamp(onPlane.Y, -half.Y * 0.95, half.Y * 0.95),
		if best == 3 then localNormal.Z * half.Z else math.clamp(onPlane.Z, -half.Z * 0.95, half.Z * 0.95)
	)
	return cf:PointToWorldSpace(inside), normal
end

-- A small white glint where the pick strikes (one pooled emitter, moved to the point).
local glintEmitter
local function glint(at: Vector3)
	if not glintEmitter or not glintEmitter.Parent then
		local holder = Instance.new("Attachment")
		holder.Name = "TapGlint"
		holder.Parent = workspace.Terrain
		glintEmitter = Instance.new("ParticleEmitter")
		glintEmitter.Texture = EffectsConfig.Texture("Sparkle")
		glintEmitter.Rate = 0
		glintEmitter.Speed = NumberRange.new(0)
		glintEmitter.Lifetime = NumberRange.new(EffectsConfig.TapGlint.Life)
		glintEmitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, EffectsConfig.TapGlint.Size * 0.4),
			NumberSequenceKeypoint.new(0.3, EffectsConfig.TapGlint.Size), NumberSequenceKeypoint.new(1, 0) })
		glintEmitter.Rotation = NumberRange.new(0, 90)
		glintEmitter.LightEmission = 1
		glintEmitter.Brightness = 3
		glintEmitter.ZOffset = 1
		glintEmitter.Parent = holder
	end
	glintEmitter.Parent.WorldPosition = at
	glintEmitter:Emit(1)
end

-- Where your tool strikes the block at contact: its tip snapped to the block's surface (the nearest point of the box;
-- a tip inside it goes out through the nearest face), and that face's outward normal. No tip: the middle of the face
-- towards the camera.
function TapFeedback.ContactPoint(block: BasePart, tip: Vector3?): (Vector3, Vector3)
	if not tip then
		return TapFeedback.StrikePoint(block, nil)
	end
	local cf, half = block.CFrame, block.Size / 2
	local q = cf:PointToObjectSpace(tip)
	local axes = { Vector3.xAxis, Vector3.yAxis, Vector3.zAxis }
	local coords = { q.X, q.Y, q.Z }
	local halves = { half.X, half.Y, half.Z }
	local best, bestValue = 1, -math.huge
	for i = 1, 3 do
		local outside = math.abs(coords[i]) - halves[i] -- (> 0: outside this pair of faces; the largest is the face)
		if outside > bestValue then
			best, bestValue = i, outside
		end
	end
	local sign = if coords[best] >= 0 then 1 else -1
	local snapped = {}
	for i = 1, 3 do
		snapped[i] = if i == best then sign * halves[i] else math.clamp(coords[i], -halves[i], halves[i])
	end
	return cf:PointToWorldSpace(Vector3.new(snapped[1], snapped[2], snapped[3])), cf:VectorToWorldSpace(axes[best] * sign)
end

-- Ice chips off the point you hit, a little crystal spray and your tool's sparks (the doc's "Every hit"): the glint and
-- a magical tool's burst at once, the pieces once the hit-stop (`hold` seconds) is over, ChipBoost times faster.
local function chips(view, point: Vector3, normal: Vector3, hold: number?, other: { Crystal: Color3, Spark: Color3, Impact: any, Tier: number, Share: number }?)
	local block = view.block
	local camera = workspace.CurrentCamera
	local toCamera = camera.CFrame.Position - point
	toCamera = if toCamera.Magnitude > 0 then toCamera.Unit else normal
	local out = (normal + toCamera * CHIPS.TowardCamera).Unit
	local at = point + normal * 0.15
	if not other then
		glint(at)
	end
	local function direction(): Vector3
		local stray = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 2 * CHIPS.Spread
		return (out + stray + Vector3.new(0, 0.35, 0)).Unit
	end
	local boost = if hold and hold > 0 then SwingConfig.HitStop.ChipBoost else 1
	local function speed(): number
		return (CHIPS.Speed[1] + math.random() * (CHIPS.Speed[2] - CHIPS.Speed[1])) * boost
	end
	local crystal, spark, impact, tier
	if other then
		crystal, spark, impact, tier = other.Crystal, other.Spark, other.Impact, other.Tier
	else
		crystal, spark, impact, tier = colours()
		ToolFX.Hit(tier, at, out) -- (a magical tool's themed burst: fire, lightning, stars...)
	end
	local share = if other then other.Share else 1
	local colour = block.Color
	local function burst()
		for _ = 1, Effects.Count(math.round(CHIPS.Chips * impact.Chips * share)) do
			emit("Chip", at, direction() * speed(), Vector3.one * (0.25 + math.random() * 0.3) * impact.ChipSize, colour, Enum.Material.Ice)
		end
		for _ = 1, Effects.Count(math.round(CHIPS.Crystals * share)) do
			emit("Crystal", at, direction() * speed() * 0.8 + Vector3.new(0, 6, 0), Vector3.one * 0.32, crystal, Enum.Material.Neon)
		end
		for _ = 1, Effects.Count(math.round(CHIPS.Sparks * impact.Sparks * share)) do
			emit("Spark", at, direction() * speed() * 1.4, Vector3.new(0.1, 0.1, 0.65), spark, Enum.Material.Neon)
		end
	end
	if hold and hold > 0 then
		task.delay(hold, burst)
	else
		burst()
	end
end

-- Ice shards and snow puffs towards the camera (Juice, SwingConfig.Juice.Shards): on your heavier hits and higher notes,
-- bigger shards of the block's ice and a puff of snow fly off the point you hit, towards the camera, once the
-- hit-stop is over. None with reduced effects.
local puffEmitter
local function puff(at: Vector3, toward: Vector3, count: number, size: number)
	if not puffEmitter or not puffEmitter.Parent then
		local holder = Instance.new("Attachment")
		holder.Name = "TapPuff"
		holder.Parent = workspace.Terrain
		puffEmitter = Instance.new("ParticleEmitter")
		puffEmitter.Texture = EffectsConfig.Texture("SmokePuff")
		puffEmitter.Rate = 0
		puffEmitter.EmissionDirection = Enum.NormalId.Front
		puffEmitter.SpreadAngle = Vector2.new(35, 35)
		puffEmitter.Speed = NumberRange.new(6, 12)
		puffEmitter.Drag = 4
		puffEmitter.Lifetime = NumberRange.new(0.45, 0.7)
		puffEmitter.Rotation = NumberRange.new(0, 360)
		puffEmitter.RotSpeed = NumberRange.new(-60, 60)
		puffEmitter.Color = ColorSequence.new(Color3.fromRGB(245, 250, 255))
		puffEmitter.LightInfluence = 0.6
		puffEmitter.Parent = holder
	end
	puffEmitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.4), NumberSequenceKeypoint.new(1, size) })
	puffEmitter.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 1) })
	puffEmitter.Parent.WorldCFrame = CFrame.lookAt(at, at + toward)
	puffEmitter:Emit(count)
end

local function shards(view, point: Vector3, normal: Vector3, hit, hold: number?)
	if Effects.Reduced() or not Juice.Enabled() then
		return
	end
	local settings = SwingConfig.Juice.Shards
	local _, _, impact, tier = colours()
	local weight = (tier - 1) / (SwingConfig.WeightTier - 1)
	local heavy = hit ~= nil and (hit.Finisher == true or hit.Crescendo ~= nil or hit.Accent == true)
	local count = JuiceRules.Shards(weight, Juice.Heat(), heavy, settings)
	count = JuiceRules.PhoneShards(count, SwingConfig.Juice, UIKit.TouchLayout())
	if count <= 0 then
		return
	end
	local camera = workspace.CurrentCamera
	local toCamera = camera.CFrame.Position - point
	toCamera = if toCamera.Magnitude > 0 then toCamera.Unit else normal
	local toward = (normal * (1 - settings.Toward) + toCamera * settings.Toward).Unit
	local at = point + normal * 0.2
	local colour = view.block.Color:Lerp(Color3.new(1, 1, 1), 0.35)
	local function burst()
		for _ = 1, count do
			local stray = Vector3.new(math.random() - 0.5, math.random() - 0.3, math.random() - 0.5) * 0.9
			local direction = (toward + stray).Unit
			local length = settings.Size * impact.ChipSize * (0.7 + math.random() * 0.6)
			emit("Shard", at, direction * settings.Speed * (0.75 + math.random() * 0.5) + Vector3.new(0, 4, 0),
				Vector3.new(length * 0.35, length, length * 0.18), colour, Enum.Material.Glass, settings.Life)
		end
		local puffs = math.floor(count * settings.PuffShare + 0.5)
		if puffs > 0 then
			puff(at, toward, puffs, settings.PuffSize * (0.8 + 0.4 * weight))
		end
	end
	if hold and hold > 0 then
		task.delay(hold, burst)
	else
		burst()
	end
end

-- The click burst and the damage number ----------------------------------------------------------

local bursts = {} -- the pool: { frame, parts..., startedAt (nil = free) }
local nextBurst = 1
local NUMBERS = EffectsConfig.DamageNumbers
local NUMBER_FONT = SwingConfig.Juice.Font -- (the numbers' font and its size scale)
local numbers = {} -- the pool: { label, badge, scale, startedAt (nil = free), at, tilt, fadeAt, serial, look, px }
local serials = 0
local hudFloor = nil -- () -> the lowest y (this gui's coordinates) of the block's bar, the streak meter and the chips

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function newBurst()
	local frame = Instance.new("Frame")
	frame.Name = "Burst"
	frame.BackgroundTransparency = 1
	frame.Size = UDim2.fromOffset(0, 0)
	frame.Visible = false
	frame.Parent = screen()
	local flash = Instance.new("Frame")
	flash.Name = "Flash"
	flash.AnchorPoint = Vector2.new(0.5, 0.5)
	flash.BackgroundColor3 = WHITE
	flash.BorderSizePixel = 0
	flash.Parent = frame
	UIKit.Corner(flash, 999)
	local streaks = {}
	for i = 1, SETTINGS.Streaks do
		local streak = Instance.new("Frame")
		streak.Name = "Streak" .. i
		streak.AnchorPoint = Vector2.new(0.5, 0.5)
		streak.BackgroundColor3 = WHITE
		streak.BorderSizePixel = 0
		streak.Parent = frame
		UIKit.Corner(streak, 3)
		table.insert(streaks, { frame = streak, angle = 0 })
	end
	return { frame = frame, flash = flash, streaks = streaks, startedAt = nil, plain = false }
end

local function newNumber()
	local label = UIKit.Label(screen(), "DamageNumber", "", NUMBERS.Size, WHITE)
	label.Font = NUMBER_FONT.Face
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.TextTruncate = Enum.TextTruncate.None
	label.Visible = false
	label.ZIndex = 2
	label.Active = false -- (it never takes a click: a tap through a falling number still lands)
	label.Outline.Color = NUMBERS.Outline
	-- the Crescendo's "x3", just right of the number
	local badge = UIKit.Label(label, "Badge", "", NUMBERS.Size, NUMBERS.Crescendo.Colour)
	badge.Font = NUMBER_FONT.Face
	badge.AnchorPoint = Vector2.new(0, 0.5)
	badge.TextXAlignment = Enum.TextXAlignment.Left
	badge.TextTruncate = Enum.TextTruncate.None
	badge.Visible = false
	badge.ZIndex = 3
	badge.Outline.Color = NUMBERS.Outline
	local scale = Instance.new("UIScale")
	scale.Parent = label
	return { label = label, badge = badge, scale = scale, startedAt = nil, at = Vector2.zero, tilt = 0, serial = 0 }
end

-- The number's text, and its badge just after it.
local function setNumber(entry, damage: number)
	local label = entry.label
	label.Text = NumberFormat.Short(math.max(0, damage))
	if entry.gold then
		entry.gold.Text, entry.shine.Text = label.Text, label.Text
		-- (just the digits' width, so the rainbow runs across them, not across the label's wide box)
		entry.gold.Size = UDim2.new(0, label.TextBounds.X + 6, 1, 0)
	end
	local badge = entry.badge
	if badge.Visible then
		badge.Position = UDim2.new(0.5, label.TextBounds.X / 2 + 4, 0.5, 0)
	end
end

-- HUD.client: where the HUD's top band ends (the numbers stay below it).
function TapFeedback.SetHudFloor(callback: () -> number?)
	hudFloor = callback
end

local function showBurst(at: Vector2, plain: boolean)
	if #bursts < SETTINGS.MaxBursts then
		table.insert(bursts, newBurst())
	end
	local burst = bursts[nextBurst] or bursts[1]
	nextBurst = (nextBurst % SETTINGS.MaxBursts) + 1
	burst.frame.Position = UDim2.fromOffset(at.X, at.Y)
	burst.frame.Visible = true
	burst.plain = plain
	local turn = math.random() * 360
	for i, streak in burst.streaks do
		streak.angle = math.rad(turn + (i - 1) * 360 / #burst.streaks + (math.random() - 0.5) * 24)
		streak.frame.Visible = not plain
	end
	burst.startedAt = os.clock()
end

-- The rainbow across the Crescendo's number, `phase` colours round (Juice: SwingConfig.Juice.Rainbow).
local function rainbowAcross(phase: number): ColorSequence
	local keys = {}
	local count = #SwingConfig.Juice.Rainbow.Colours
	for i = 0, 12 do
		table.insert(keys, ColorSequenceKeypoint.new(i / 12, Juice.Rainbow(phase + i / 12 * count)))
	end
	return ColorSequence.new(keys)
end

-- The Crescendo's layers over a number (made the first time one is needed): a gold outline inside the dark one, and the
-- rainbow text on top (a gradient on the number itself would tint its outline too).
local function shineLayers(entry)
	if entry.gold then
		return
	end
	local function layer(parent: Instance, name: string, colour: Color3): TextLabel
		local label = UIKit.Label(parent, name, "", NUMBERS.Size, colour)
		label.Font = NUMBER_FONT.Face
		label.AnchorPoint = Vector2.zero
		label.Position, label.Size = UDim2.fromScale(0, 0), UDim2.fromScale(1, 1)
		label.TextXAlignment = Enum.TextXAlignment.Center
		label.TextTruncate = Enum.TextTruncate.None
		label.ZIndex = 2
		return label
	end
	local gold = layer(entry.label, "Gold", SwingConfig.Juice.Rainbow.Gold)
	gold.AnchorPoint, gold.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5) -- (sized to the digits: setNumber)
	gold.Outline.Color = SwingConfig.Juice.Rainbow.Gold
	local shine = layer(gold, "Shine", WHITE)
	shine.Outline.Enabled = false
	local gradient = Instance.new("UIGradient")
	gradient.Parent = shine
	gold.Visible = false
	entry.gold, entry.shine, entry.gradient = gold, shine, gradient
end

-- A damage number popping out of `at` (the contact point on screen). Returns a reference for the server's correction.
local function showNumber(at: Vector2, damage: number, look)
	local now = os.clock()
	-- falling (Juice: SwingConfig.Juice.Fall) unless reduced effects or the juice is off: then they rise and fade in place
	local FALL = SwingConfig.Juice.Fall
	local falling = Juice.Enabled() and not Effects.Reduced()
	local cap = if falling then JuiceRules.FallCap(SwingConfig.Juice, UIKit.TouchLayout()) else NUMBERS.MaxShown
	-- at most `cap` at once: the oldest one still up fades out quickly
	local alive, oldest = 0, nil
	for _, entry in numbers do
		if entry.startedAt and not entry.fadeAt then
			alive += 1
			if not oldest or entry.startedAt < oldest.startedAt then
				oldest = entry
			end
		end
	end
	if oldest and alive >= cap then
		oldest.fadeAt = now
	end
	local entry = nil
	for _, candidate in numbers do
		if not candidate.startedAt then
			entry = candidate
			break
		end
	end
	if not entry then
		if #numbers < cap + 2 then
			entry = newNumber()
			table.insert(numbers, entry)
		else
			for _, candidate in numbers do
				if not entry or candidate.startedAt < entry.startedAt then
					entry = candidate
				end
			end
		end
	end
	serials += 1
	entry.serial = serials
	entry.look = look
	entry.fadeAt = nil
	entry.fadeSeconds = if falling then FALL.FadeSeconds else NUMBERS.FadeSeconds
	local crescendo = look.Kind == "Crescendo"
	local size = if falling and crescendo then look.Size * FALL.Crescendo.Size else look.Size
	local px = math.max(NUMBERS.MinPx, math.floor(size * NUMBER_FONT.Scale * UIKit.HudPx() + 0.5))
	entry.px = px
	local label = entry.label
	label.TextSize = px
	label.Size = UDim2.fromOffset(px * 8, px + 8)
	label.TextColor3 = look.Colour
	label.Outline.Thickness = math.clamp(px / 10, 1.5, 5)
	-- the Crescendo's rainbow shimmer over a gold outline (inside the dark one, which grows to keep it framed)
	if look.Shimmer then
		shineLayers(entry)
		local gold = math.max(1, SwingConfig.Juice.Rainbow.GoldOutline * UIKit.HudPx())
		entry.gold.TextSize, entry.shine.TextSize = px, px
		entry.gold.Outline.Thickness = gold
		label.Outline.Thickness += gold
		entry.gradient.Color = rainbowAcross(look.Hue or 0)
	end
	if entry.gold then
		entry.gold.Visible = look.Shimmer == true
	end
	local badge = entry.badge
	badge.Visible = look.Badge ~= nil
	badge.Text = look.Badge or ""
	badge.TextSize = math.max(NUMBERS.MinPx, math.floor(px * NUMBERS.Crescendo.Badge + 0.5))
	badge.Size = UDim2.fromOffset(px * 3, px + 8)
	badge.Outline.Thickness = math.clamp(badge.TextSize / 10, 1.5, 5)
	setNumber(entry, damage)
	-- out of the contact point, a little up and to one side
	local angle = math.rad(-90 + (math.random() - 0.5) * 120)
	local distance = lerp(NUMBERS.Offset[1], NUMBERS.Offset[2], math.random()) * UIKit.HudPx()
	entry.at = at + Vector2.new(math.cos(angle), math.sin(angle)) * distance
	entry.tilt = (if math.random() < 0.5 then -1 else 1) * NUMBERS.Wobble
	entry.falling = falling
	if falling then
		-- a random tilt either way, a kick up with a sideways drift, then gravity; the Crescendo's hangs and falls slower
		local side = if math.random() < 0.5 then -1 else 1
		entry.tilt = JuiceRules.FallTilt(math.random(), side, SwingConfig.Juice)
		entry.spin = side * FALL.Spin * (0.4 + 0.6 * math.random())
		entry.kick = FALL.Kick * (0.85 + 0.3 * math.random())
		entry.drift = (math.random() * 2 - 1) * FALL.Drift
		entry.gravity = FALL.Gravity * (if crescendo then FALL.Crescendo.Gravity else 1)
		entry.hang = if crescendo then FALL.Crescendo.Hang else 0
		entry.life = FALL.Seconds * (if crescendo then FALL.Crescendo.Seconds else 1) + entry.hang
	end
	label.Visible = true
	entry.startedAt = now
	return { entry = entry, serial = serials, value = damage }
end

local function update()
	local now = os.clock()
	local hud = UIKit.HudScale()
	for _, burst in bursts do
		if burst.startedAt then
			local t = (now - burst.startedAt) / SETTINGS.BurstSeconds
			if t >= 1 then
				burst.startedAt = nil
				burst.frame.Visible = false
			else
				local ease = 1 - (1 - t) ^ 3
				local size = lerp(SETTINGS.FlashSize[1], SETTINGS.FlashSize[2], ease) * hud
				burst.flash.Size = UDim2.fromOffset(size, size)
				burst.flash.BackgroundTransparency = lerp(0.05, 1, t)
				if not burst.plain then
					local reach = lerp(SETTINGS.StreakReach[1], SETTINGS.StreakReach[2], ease) * hud
					local length = lerp(SETTINGS.StreakLength[1], SETTINGS.StreakLength[2], t) * hud
					for _, streak in burst.streaks do
						local direction = Vector2.new(math.cos(streak.angle), math.sin(streak.angle))
						streak.frame.Position = UDim2.fromOffset(direction.X * reach, direction.Y * reach)
						streak.frame.Size = UDim2.fromOffset(length, math.max(2, 3 * hud))
						streak.frame.Rotation = math.deg(streak.angle)
						streak.frame.BackgroundTransparency = lerp(0, 1, t ^ 1.5)
					end
				end
			end
		end
	end
	local floor, px1080 = nil, UIKit.HudPx()
	local viewport = workspace.CurrentCamera.ViewportSize
	local width = viewport.X
	for _, number in numbers do
		if number.startedAt then
			local seconds = now - number.startedAt
			local falling = number.falling
			local t = seconds / (if falling then number.life else NUMBERS.Seconds)
			local fade = if falling
				then JuiceRules.FallFade(t, SwingConfig.Juice.Fall.FadeFrom)
				else math.clamp((t - 0.5) / 0.5, 0, 1)
			if number.fadeAt then
				fade = math.max(fade, (now - number.fadeAt) / number.fadeSeconds)
			end
			-- (a falling one is done once it has left the bottom of the screen)
			local offset = if falling
				then JuiceRules.FallOffset(seconds, number.kick * px1080, number.drift * px1080, number.gravity * px1080, number.hang)
				else nil
			local gone = offset ~= nil and number.at.Y + offset.Y - number.px > viewport.Y
			if t >= 1 or fade >= 1 or gone then
				number.startedAt = nil
				number.label.Visible = false
			else
				-- pop: up past full size, then settle back (never drawn under MinPx); a rotate wobble that dies away
				local look = number.look
				local from = math.max(0.6, NUMBERS.MinPx / number.px)
				local scale
				if seconds < 0.08 then
					scale = lerp(from, look.Pop, seconds / 0.08)
				elseif seconds < 0.24 then
					local s = (seconds - 0.08) / 0.16
					scale = lerp(look.Pop, 1, 1 - (1 - s) ^ 2)
				else
					scale = 1
				end
				number.scale.Scale = scale
				local x, y
				if offset then
					-- falling: tilted, spinning slowly once it leaves
					number.label.Rotation = number.tilt + number.spin * math.max(0, seconds - number.hang)
					x, y = number.at.X + offset.X, number.at.Y + offset.Y
				else
					number.label.Rotation = number.tilt * math.exp(-seconds * 7) * math.cos(seconds * 38)
					x, y = number.at.X, number.at.Y - NUMBERS.Rise * px1080 * (1 - (1 - t) ^ 2)
				end
				-- never over the block's bar, the streak meter or the chips under them
				if floor == nil then
					floor = (if hudFloor then hudFloor() else nil) or -math.huge
				end
				y = math.max(y, floor + NUMBERS.HudGap + number.px * scale * 0.55)
				local halfWidth = number.px * 2
				x = math.clamp(x, halfWidth, math.max(halfWidth, width - halfWidth))
				number.label.Position = UDim2.fromOffset(x, y)
				local shown = look.Transparency + (1 - look.Transparency) * fade
				number.label.TextTransparency = shown
				number.label.Outline.Transparency = shown
				-- the rainbow: the number drifts on through the colours as it floats up; the Crescendo's shimmers
				if look.Shimmer and number.gold then
					local rainbow = SwingConfig.Juice.Rainbow
					number.gradient.Color = rainbowAcross((look.Hue or 0) + seconds * rainbow.Shimmer * #rainbow.Colours)
					number.gold.TextTransparency, number.gold.Outline.Transparency = shown, shown
					number.shine.TextTransparency = shown
				elseif look.Hue then
					number.label.TextColor3 = JuiceRules.NumberColour(look.Hue, t, SwingConfig.Juice.Rainbow)
				end
				if number.badge.Visible then
					number.badge.TextTransparency = shown
					number.badge.Outline.Transparency = shown
				end
			end
		end
	end
end
RunService.RenderStepped:Connect(update)

-- Where a gamepad tap shows: the ice block on screen (or the screen's centre).
local function blockOnScreen(index: number?): Vector2
	local camera = workspace.CurrentCamera
	local view = index and IceBlocks.View(index)
	if view and view.block then
		local point, visible = camera:WorldToScreenPoint(view.block.Position)
		if visible then
			return Vector2.new(point.X, point.Y)
		end
	end
	return camera.ViewportSize / 2
end

-- A number or word floating up from where you tapped.
function TapFeedback.Float(screenPosition: Vector2?, text: string, color: Color3?)
	local camera = workspace.CurrentCamera
	local at = screenPosition or (camera.ViewportSize / 2)
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Size = UDim2.fromOffset(160, 44)
	label.Position = UDim2.fromOffset(at.X + math.random(-20, 20), at.Y - 20)
	label.Font = UITheme.Font
	label.TextScaled = true
	label.TextColor3 = color or Color3.fromRGB(190, 240, 255)
	label.TextStrokeTransparency = 0
	label.Text = text
	label.Parent = screen()
	local tween = TweenService:Create(label, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Position = label.Position - UDim2.fromOffset(0, 90),
		TextTransparency = 1,
		TextStrokeTransparency = 1,
	})
	tween:Play()
	tween.Completed:Once(function()
		label:Destroy()
	end)
end

-- Predicted HP: the damage of your counted contacts the server hasn't counted yet. Cleared for a new block (its level
-- or rescue count changed).
local ledger = SwingRules.Ledger(SwingConfig.Predict)
local ledgerKey = nil
local function blockKey(view): string
	return `{view.attrs:GetAttribute("Level")}:{view.attrs:GetAttribute("RescueCount")}`
end
IceBlocks.SetPredictor(function(view): number
	local key = blockKey(view)
	if key ~= ledgerKey then
		ledger:Clear()
		ledgerKey = key
		return 0
	end
	return ledger:Outstanding(os.clock())
end)
player:GetAttributeChangedSignal("AutoSeq"):Connect(function()
	local id = player:GetAttribute("AutoSeq")
	if type(id) == "number" then
		ledger:AckAuto(id)
	end
end)
player:GetAttributeChangedSignal("TapSeq"):Connect(function()
	local seq = player:GetAttribute("TapSeq")
	if type(seq) == "number" then
		ledger:Ack(seq)
	end
end)

local function syncLedger(view)
	local key = blockKey(view)
	if key ~= ledgerKey then
		ledger:Clear()
		ledgerKey = key
	end
end

-- Room for the block's creature (PetRules.Admit, as the server decides): a full inventory holds the block on its last
-- sliver, so no final blow is predicted then.
local function hasRoom(view): boolean
	local data = ClientState.Data()
	local creatureId = view.attrs:GetAttribute("CreatureId")
	if not data or type(data.Pets) ~= "table" or type(creatureId) ~= "string" then
		return true
	end
	local ok, verdict = pcall(PetRules.Admit, data.Pets, data.Equipped or {}, creatureId)
	return not ok or verdict ~= "Full"
end

local function ownView()
	local index = player:GetAttribute("PlotIndex")
	local view = type(index) == "number" and IceBlocks.View(index) or nil
	return view, index
end

function TapFeedback.FinalNext(): boolean
	local view = ownView()
	if not view or not view.present or view.reveal or IceBlocks.Bursting(view) then
		return false
	end
	local hp = view.attrs:GetAttribute("Hp")
	if type(hp) ~= "number" then
		return false
	end
	syncLedger(view)
	local damage = TapFeedback.TapDamage() * SwingStreak.NextMultiplier()
	return SwingRules.FinisherNext(hp, ledger:Outstanding(os.clock()), damage, view.attrs:GetAttribute("AwaitTap") == true, hasRoom(view))
end

-- The damage numbers waiting for the server's figure: one entry per counted contact (its number's reference, or false
-- when none showed), in the order struck. Your taps' go with their batch (TapHits, matched from the end: the server
-- takes the batch's last taps when it caps one); Auto Pick's by its id (AutoHit, which can come before the contact).
local DAMAGE_NUMBERS = EffectsConfig.DamageNumbers
local unsent = {}
local batches = {} -- [seq] = { refs }
local autoRefs = {} -- [id] = ref
local autoDamage = {} -- [id] = the server's damage, arrived before its number

local function correct(ref, damage: number?)
	if not ref or type(damage) ~= "number" then
		return
	end
	local entry = ref.entry
	-- (the pooled label may show a newer number by now: only the one it was)
	if entry.serial == ref.serial and entry.startedAt and math.abs(damage - ref.value) > 1e-9 * math.max(1, damage) then
		ref.value = damage
		setNumber(entry, damage)
	end
end

player:GetAttributeChangedSignal("TapHits"):Connect(function()
	local seq, damages = SwingRules.DecodeHits(player:GetAttribute("TapHits"))
	if not seq then
		return
	end
	local refs = batches[seq]
	if refs then
		local offset = #damages - #refs
		for i, ref in refs do
			correct(ref, damages[i + offset])
		end
	end
	for old in batches do
		if old <= seq then
			batches[old] = nil
		end
	end
end)
player:GetAttributeChangedSignal("AutoHit"):Connect(function()
	local id, damages = SwingRules.DecodeHits(player:GetAttribute("AutoHit"))
	if not id or damages[1] == nil then
		return
	end
	if autoRefs[id] then
		correct(autoRefs[id], damages[1])
		autoRefs[id] = nil
	else
		autoDamage[id] = damages[1]
	end
	for old in autoRefs do
		if old < id - 50 then
			autoRefs[old] = nil
		end
	end
	for old in autoDamage do
		if old < id - 50 then
			autoDamage[old] = nil
		end
	end
end)

-- Shows a hit's damage number at `at` and keeps it for the server's figure.
local function damageNumber(at: Vector2?, hit, damage: number, autoId: number?)
	local look = SwingRules.DamageLook(hit or {}, DAMAGE_NUMBERS)
	-- the rainbow (Juice): each number of yours the next colour round (its click's), the Crescendo's shimmering; Auto
	-- Pick's keep their pale look
	if look.Kind ~= "Auto" and Juice.Enabled() then
		look.Hue = Juice.TakeHue()
		look.Colour = JuiceRules.NumberColour(look.Hue, 0, SwingConfig.Juice.Rainbow)
		look.Shimmer = look.Kind == "Crescendo"
	end
	if autoId and autoDamage[autoId] then
		damage = autoDamage[autoId]
		autoDamage[autoId] = nil
		autoId = nil
	end
	local ref = if at then showNumber(at, damage, look) else false
	if autoId then
		autoRefs[autoId] = ref or nil
	end
	return ref
end

-- TapInput sent the taps counted so far in batch `seq` (TapBatch's second argument).
function TapFeedback.Sent(seq: number)
	ledger:Sent(seq, os.clock())
	if #unsent > 0 then
		batches[seq] = unsent
		unsent = {}
	end
end

local streak, lastTapAt = 0, 0
local tapSounds = SoundRules.TapLimiter(AudioConfig.Rules.Tap)
-- Fires on every contact of yours that counts (the block bar chips, and shakes and flashes during Comet Power).
local tapped = Instance.new("BindableEvent")
TapFeedback.Tapped = tapped.Event

-- Your swing's contact on your own block (PickSwing, through TapInput). hit: { Tip = the tool's Tip then?, Multiplier =
-- the Rhythm Streak's (SwingStreak), ... }. counted: false for a contact past the tap cap (TapInput): the chips and the
-- sound, but no burst, no damage number and no predicted damage, since the server won't take it.
function TapFeedback.Contact(hit: { Tip: Vector3?, HitStop: number?, Multiplier: number? }?, counted: boolean?, reached: boolean?)
	if reached == false then
		return -- (the tool didn't reach the ice: a swing in the air, no hit, nothing counted)
	end
	local view, index = ownView()
	local point, damage = nil, nil
	if view and view.present then
		if counted ~= false then
			syncLedger(view)
			damage = SwingRules.HitDamage(TapFeedback.TapDamage(), hit and hit.Multiplier, SwingConfig.Streak)
			local hp = view.attrs:GetAttribute("Hp")
			if type(hp) == "number" and not IceBlocks.Bursting(view)
				and SwingRules.FinalBlow(hp, ledger:Outstanding(os.clock()), damage, view.attrs:GetAttribute("AwaitTap") == true)
			then
				SwingStreak.Resolve(hit)
				if hasRoom(view) then
					IceBlocks.FinalBurst(index)
					if hit then
						hit.Final = true -- (TapInput sends the batch at once)
					end
				end
			end
			if hit and type(hit.AutoId) == "number" then
				ledger:Expect(hit.AutoId, damage, os.clock()) -- (Auto Pick's: the server lands it, AutoSeq)
			else
				ledger:Add(damage)
			end
		end
		local hold = hit and hit.HitStop or 0
		IceBlocks.Hit(index, 0.3, hold)
		local normal
		point, normal = TapFeedback.ContactPoint(view.block, hit and hit.Tip)
		chips(view, point, normal, hold)
		if counted ~= false and not (hit and hit.AutoId) then
			local started = os.clock()
			shards(view, point, normal, hit, hold)
			Juice.Spend(started)
		end
	end
	if counted ~= false then
		tapped:Fire()
	end
	-- the swing's sounds at contact (SwingSounds); until they're uploaded, today's tap sound (capped), a little higher
	-- during a fast streak
	local now = os.clock()
	streak = if now - lastTapAt < 0.35 then math.min(streak + 1, 20) else 0
	lastTapAt = now
	local played = hit ~= nil and hit.Family ~= nil and SwingSounds.Contact(hit)
	if not played and tapSounds:Allow(now) then
		Audio.Play("Tap", { Speed = SoundRules.TapSpeed(streak, AudioConfig.Rules.Tap), Volume = if hit and hit.Db then 10 ^ (hit.Db / 20) else nil })
	end
	-- the burst and the hit's damage number (only while there is a block to hit: none while the next one slides in)
	local autoId = hit and type(hit.AutoId) == "number" and hit.AutoId or nil
	local ref = false
	if point and counted ~= false and damage then
		local onScreen, visible = workspace.CurrentCamera:WorldToScreenPoint(point)
		local at = if visible then Vector2.new(onScreen.X, onScreen.Y) else blockOnScreen(index)
		showBurst(at, Effects.Reduced())
		ref = damageNumber(at, hit, damage, autoId)
		if visible then
			Juice.Crystals(at, hit) -- (shards off the hit into the crystal counter)
		end
		-- the Rhythm Streak's Crescendo: the ring and the tool's flash (its "x3" sits beside the number)
		if hit and hit.Crescendo then
			Crescendo.Play(view and view.block, hit.Big)
			Juice.CrescendoBurst(blockOnScreen(index), hit.Big) -- (the screen's: shockwave, bloom, confetti)
		end
	end
	if counted ~= false and not autoId then
		table.insert(unsent, ref) -- (kept in step with the batch's taps, a number shown or not)
	end
end

-- An Auto Pick tap riding on your own contact (section 11; TapInput): its damage predicted until AutoSeq passes id, an
-- extra chip burst where your tool struck, a tick and its damage number (Auto Pick's look: smaller and dimmer).
function TapFeedback.AutoRide(id: number, hit)
	local view = ownView()
	if not view or not view.present then
		return
	end
	syncLedger(view)
	local damage = TapFeedback.TapDamage()
	ledger:Expect(id, damage, os.clock())
	local point, normal = TapFeedback.ContactPoint(view.block, hit and hit.Tip)
	task.delay(0.04, function()
		chips(view, point, normal, 0)
		local onScreen, visible = workspace.CurrentCamera:WorldToScreenPoint(point)
		damageNumber(if visible then Vector2.new(onScreen.X, onScreen.Y) else nil, { AutoId = id }, damage, id)
		if not SwingSounds.Tick() then
			Audio.Play("Tap", { Speed = 1.25, Volume = 0.45 })
		end
	end)
	tapped:Fire()
end

-- Another player's swing contact (SWING_SPEC section 11; ToolFX hands it over at their Contact marker): on their own
-- block, their tool's tip within SwingConfig.Others.Reach of it, through SoundRules.OtherSwings (distance, rates,
-- fast chops): Others.Chips of the burst you'd see from their tool (a finisher's twice that), and the impact as a 3D
-- sound (never their streak's notes: those are theirs).
local OTHERS = SwingConfig.Others
local otherGate = SoundRules.OtherSwings(OTHERS)
local lastOtherContact = {} -- [player] = os.clock() of their last contact shown
local function otherContact(character: Model, tool: Tool, familyName: string?, tier: number, chop: boolean, finisher: boolean)
	-- (the marker fires during the animation step, while the tool's parts are still where the last frame left them:
	-- read the tip once this frame's pose is applied)
	RunService.PreRender:Wait()
	local owner = Players:GetPlayerFromCharacter(character)
	local plotIndex = owner and owner:GetAttribute("PlotIndex")
	local view = type(plotIndex) == "number" and IceBlocks.View(plotIndex)
	if not view or not view.present or not view.block then
		return
	end
	local tipAttachment = tool:FindFirstChild("Tip", true)
	local tip = if tipAttachment and tipAttachment:IsA("Attachment") then tipAttachment.WorldPosition else nil
	if not tip then
		return
	end
	local point, normal = TapFeedback.ContactPoint(view.block, tip)
	if (tip - point).Magnitude > OTHERS.Reach then
		return -- (a swing in the air: walking, or out of reach)
	end
	local camera = workspace.CurrentCamera
	local distance = (camera.CFrame.Position - point).Magnitude
	if not otherGate:Allow(os.clock(), owner, chop, distance, EffectsConfig.Rules.OtherPlotDistance) then
		return
	end
	local look = UpgradeConfig.ToolLook(tier)
	local swing = SwingConfig.Swing(familyName or (look and look.Family), tier)
	local curve = SwingRules.Curve(tier)
	chips(view, point, normal, nil, {
		Crystal = IceLooks.CrystalColour(0),
		Spark = IceLooks.ToolSparks[tier] or IceLooks.ToolSparks[1],
		Impact = { Chips = swing.Impact.Chips * curve.ChipCount * (if finisher then 2 else 1), ChipSize = swing.Impact.ChipSize * curve.ChipSize, Sparks = swing.Impact.Sparks * curve.ChipCount },
		Tier = tier,
		Share = OTHERS.Chips,
	})
	lastOtherContact[owner] = os.clock()
	SwingSounds.Other(familyName, tier, point)
end
ToolFX.OnOtherContact(otherContact)
Players.PlayerRemoving:Connect(function(owner)
	otherGate:Forget(owner)
	lastOtherContact[owner] = nil
end)

function TapFeedback.Streak(): number
	return streak
end

-- os.clock() of your last tap (the building chip and the income tick stay quiet just after one).
function TapFeedback.LastTapAt(): number
	return lastTapAt
end

return TapFeedback
