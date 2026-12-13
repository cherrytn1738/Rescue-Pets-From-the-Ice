--[[
Juice (client): extra on-screen effects while you tap (docs/GAME_DESIGN.md "Juice"; every number SwingConfig.Juice,
tuned in the Swing Lab's "Juice:" groups; rules JuiceRules; spec tests/Juice.spec.luau). Everything grows with the
Rhythm Streak (SwingStreak): its heat (JuiceRules.Heat) makes each effect bigger, more and warmer, Cold blue at the
first note to Warm gold at the top, peaking at the Crescendo.
 * Juice.Ripple(screenPosition?)   the tap ripple: a ring and a few sparkles in this click's rainbow colour where you
                                   clicked or touched, the moment you click (TapInput; a gamepad: the block's middle), growing
                                   up the streak, and the star burst: tiny
                                   stars and snowflakes popping out in this click's colour round the rainbow (the
                                   colour its damage number gets: Juice.TakeHue), and one or two tiny crystals that
                                   hop out, bounce once and fade. Reduced effects: the ring and one crystal.
 * Juice.Crystals(at, hit)         crystal shards burst off your hit (`at`, on screen) and fly in an arc into the crystal
                                   counter, which bumps as each lands (HUD.client: Juice.SetCounter); past Crystals.Max
                                   in the air a new one merges into one already flying. Reduced effects: one a hit.
 * the frost edge glow: a soft glow on the screen's edges that builds with the streak (faint blue at the first note,
   gold near the top), fades when it breaks, flares full gold at a Crescendo and drops back. Reduced effects: no flare.
 * speed lines: while you're in the fast chops (PickSwing.Chopping), thin lines streak in from the screen's edges,
   never past SpeedLines.Depth of the way to the middle. Reduced effects: none.
 * the trail: while you tap fast (Trail.Rate a second), a short rainbow sparkle trail follows the cursor or finger,
   fading quickly. Reduced effects (and a gamepad): none.
 * Juice.CrescendoBurst(at?, big)  the Crescendo (TapFeedback, with Crescendo's ring on the ground): a gold shockwave
                                   ring across the screen from `at` (the block on screen), a quick bloom pulse and a
                                   shower of snowflake confetti; the edge glow flares full gold. Reduced effects: the ring.
 * Juice.Heat() -> number          the streak's heat now (0..1)
 * Juice.Enabled() -> boolean      false while Studio's StudioNoJuice is set (the "before" of the cost measure)
 * Juice.Spend(startedAt)          adds the time since os.clock() startedAt to the juice's cost (the pieces in other
                                   scripts time themselves with it)
All of it is drawn on the "Juice" screen, beneath the HUD (5) and the damage numbers (TapFeedback, 3), so it never
covers the bar, a number, the streak meter or a button; it hides while a window is open or the HUD is hidden (a full
reveal). Everything comes from small pools with caps, moved by one per-frame update.
Studio: the client's Workspace attribute StudioNoJuice = true turns all of it off (the cost measure's "before");
StudioJuiceCost = true makes it publish its script time, ms per frame averaged over a second, as the Workspace
attribute StudioJuiceMs (tools/studio/juice_perf.luau).
]]
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local EffectsConfig = require(ReplicatedStorage.EffectsConfig)
local JuiceRules = require(ReplicatedStorage.JuiceRules)
local SwingConfig = require(ReplicatedStorage.SwingConfig)
local UIKit = require(ReplicatedStorage.UIKit)
local Effects = require(script.Parent.Effects)
local IceBlocks = require(script.Parent.IceBlocks)
local PickSwing = require(script.Parent.PickSwing)
local SwingStreak = require(script.Parent.SwingStreak)

local Juice = {}

local player = Players.LocalPlayer
local J = SwingConfig.Juice -- (read through J each time: the Lab changes its numbers live)
local IS_STUDIO = RunService:IsStudio()
local SPARKLE = EffectsConfig.Texture("Sparkle")
local SNOWFLAKE = EffectsConfig.Texture("Snowflake")
local STAR = EffectsConfig.Texture("Star")
local CRYSTAL = UIKit.IconImage("Crystal")

local gui, root = UIKit.Screen("Juice", 2)
gui.Name = "Juice"

-- The cost ----------------------------------------------------------------------------------------------------------

local spent, frames, costFrom = 0, 0, os.clock()
function Juice.Spend(startedAt: number)
	spent += os.clock() - startedAt
end
local function publishCost()
	frames += 1
	local now = os.clock()
	if now - costFrom >= 1 then
		if IS_STUDIO and Workspace:GetAttribute("StudioJuiceCost") == true then
			Workspace:SetAttribute("StudioJuiceMs", spent / math.max(frames, 1) * 1000)
		end
		spent, frames, costFrom = 0, 0, now
	end
end

function Juice.Enabled(): boolean
	return not (IS_STUDIO and Workspace:GetAttribute("StudioNoJuice") == true)
end

-- The streak's heat -------------------------------------------------------------------------------------------------

local heat = 0
local glowOn, glowHeat, flareAt = false, 0, -math.huge -- (the edge glow's own: it drops back after a Crescendo)
SwingStreak.Changed:Connect(function(info)
	heat = JuiceRules.Heat(info.Step, SwingConfig.Streak.Steps)
	local kind = info.Kind
	if kind == "Break" or kind == "Reset" or kind == "Resolve" then
		glowOn = false
	elseif kind == "Crescendo" then
		glowOn, glowHeat, flareAt = true, 0, os.clock()
	elseif (info.Step or 0) >= 1 then
		glowOn, glowHeat = true, heat
	end
end)

function Juice.Heat(): number
	return heat
end

-- The rainbow (SwingConfig.Juice.Rainbow) ---------------------------------------------------------------------------

-- Where the rainbow is now (in colours), the last second's clicks (the tap rate) and each click's hue waiting for its
-- contact's damage number (the click comes first; the number at the swing's contact).
local hue = 0
local clicks = {}
local waiting = {} -- { hue, at }

local function tapRate(now: number): number
	while clicks[1] and now - clicks[1] > 1 do
		table.remove(clicks, 1)
	end
	return JuiceRules.TapRate(clicks, now, 1)
end

-- One more hit round the rainbow (`click`: a click of yours, counted in the tap rate).
local function advance(now: number, click: boolean): number
	if click then
		table.insert(clicks, now)
		if #clicks > 30 then
			table.remove(clicks, 1)
		end
	end
	hue = (hue + JuiceRules.HueStep(tapRate(now), J.Rainbow)) % #J.Rainbow.Colours
	return hue
end

-- A click: its hue, kept for the number of the contact it makes.
local function clickHue(now: number): number
	local mine = advance(now, true)
	table.insert(waiting, { hue = mine, at = now })
	if #waiting > 3 then
		table.remove(waiting, 1)
	end
	return mine
end

-- TapFeedback: the hue of a damage number of yours (its click's, or the next one round).
function Juice.TakeHue(): number
	local now = os.clock()
	while waiting[1] and now - waiting[1].at > J.Rainbow.HueWait do
		table.remove(waiting, 1)
	end
	local entry = table.remove(waiting, 1)
	return if entry then entry.hue else advance(now, false)
end

function Juice.Rainbow(position: number): Color3
	return JuiceRules.Rainbow(position, J.Rainbow.Colours)
end

-- Where the cursor or finger is (the trail), in this screen's coordinates (like the click's: below the top bar).
local pointer: Vector2? = nil
UserInputService.InputChanged:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
		pointer = Vector2.new(input.Position.X, input.Position.Y)
	end
end)

-- Pools -------------------------------------------------------------------------------------------------------------

-- Little pictures that fly, spin and fade (sparkles): { obj, born, life, at, velocity, gravity, size, endSize, spin,
-- turn, fadeFrom }; born = nil when free.
local sprites = {}
local function sprite()
	local oldest = nil
	for _, entry in sprites do
		if not entry.born then
			return entry
		end
		if not oldest or entry.born < oldest.born then
			oldest = entry
		end
	end
	if #sprites < JuiceRules.SpriteCap(J, UIKit.TouchLayout()) then
		local image = Instance.new("ImageLabel")
		image.Name = "Sprite"
		image.BackgroundTransparency = 1
		image.AnchorPoint = Vector2.new(0.5, 0.5)
		image.Visible = false
		image.Parent = root
		local entry = { obj = image }
		table.insert(sprites, entry)
		return entry
	end
	return oldest -- (the cap: the oldest one is reused)
end

local function fly(at: Vector2, velocity: Vector2, options)
	local entry = sprite()
	local image = entry.obj
	image.Image = options.Image or SPARKLE
	image.ImageColor3 = options.Colour or Color3.new(1, 1, 1)
	image.ImageTransparency = 0
	image.ZIndex = options.ZIndex or 2
	image.Rotation = math.random(0, 360)
	image.Visible = true
	entry.born, entry.life = os.clock(), options.Life or 0.4
	entry.at, entry.velocity, entry.gravity = at, velocity, options.Gravity or 0
	entry.size, entry.endSize = options.Size, options.EndSize or options.Size * 0.3
	entry.spin, entry.turn = image.Rotation, options.Spin or (math.random() - 0.5) * 360
	entry.fadeFrom = options.FadeFrom or 0.4
	entry.ease = options.Ease == true -- (popping out: fast at first, settling; the same distance as without)
	entry.floor, entry.keep = options.Floor, options.Keep or 0 -- (a floor to bounce on once: the crystal pops)
	return entry
end

local function stepSprites(now: number)
	for _, entry in sprites do
		local born = entry.born
		if born then
			local age = now - born
			local t = age / entry.life
			local image = entry.obj
			if t >= 1 then
				entry.born = nil
				image.Visible = false
			else
				local at
				if entry.ease then
					at = entry.at + entry.velocity * entry.life * (1 - (1 - t) ^ 3)
				elseif entry.floor then
					at = JuiceRules.Bounce(entry.at, entry.velocity, entry.gravity, entry.floor, entry.keep, age)
				else
					at = entry.at + entry.velocity * age + Vector2.new(0, 0.5 * entry.gravity * age * age)
				end
				image.Position = UDim2.fromOffset(at.X, at.Y)
				local size = entry.size + (entry.endSize - entry.size) * t
				image.Size = UDim2.fromOffset(size, size)
				image.Rotation = entry.spin + entry.turn * age
				image.ImageTransparency = if t > entry.fadeFrom then (t - entry.fadeFrom) / (1 - entry.fadeFrom) else 0
			end
		end
	end
end

-- Rings that grow and fade (the ripple): { obj, stroke, born, life, at, from, to, thickness, transparency }.
local rings = {}
local function ring(max: number)
	local oldest = nil
	for _, entry in rings do
		if not entry.born then
			return entry
		end
		if not oldest or entry.born < oldest.born then
			oldest = entry
		end
	end
	if #rings < max then
		local frame = Instance.new("Frame")
		frame.Name = "Ring"
		frame.BackgroundTransparency = 1
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.Visible = false
		frame.Parent = root
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = frame
		local stroke = Instance.new("UIStroke")
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Parent = frame
		local entry = { obj = frame, stroke = stroke }
		table.insert(rings, entry)
		return entry
	end
	return oldest
end

local function stepRings(now: number)
	for _, entry in rings do
		local born = entry.born
		if born then
			local t = (now - born) / entry.life
			if t >= 1 then
				entry.born = nil
				entry.obj.Visible = false
			else
				local ease = 1 - (1 - t) ^ 3
				local size = entry.from + (entry.to - entry.from) * ease
				entry.obj.Size = UDim2.fromOffset(size, size)
				entry.stroke.Thickness = math.max(1, entry.thickness * (1 - 0.6 * t))
				entry.stroke.Transparency = entry.transparency + (1 - entry.transparency) * t
			end
		end
	end
end

-- 1. The tap ripple ------------------------------------------------------------------------------------------------

-- Your block's middle on screen (a gamepad tap has no point).
local function blockOnScreen(): Vector2?
	local index = player:GetAttribute("PlotIndex")
	local view = type(index) == "number" and IceBlocks.View(index) or nil
	if not view or not view.block then
		return nil
	end
	local point, visible = Workspace.CurrentCamera:WorldToScreenPoint(view.block.Position)
	return if visible then Vector2.new(point.X, point.Y) else nil
end

function Juice.Ripple(screenPosition: Vector2?)
	if not Juice.Enabled() or not gui.Enabled then
		return
	end
	local started = os.clock()
	local mine = clickHue(started) -- (this click's colour round the rainbow, for its number and its stars)
	if screenPosition then
		pointer = screenPosition -- (the trail: the click is where the pointer is)
	end
	local at = screenPosition or blockOnScreen()
	if not at then
		return
	end
	local R, px = J.Ripple, UIKit.HudPx()
	local colour = JuiceRules.Rainbow(mine, J.Rainbow.Colours) -- (the click's colour round the rainbow)
	local entry = ring(R.Max)
	entry.born, entry.life = started, R.Seconds
	entry.from, entry.to = R.Start * px, JuiceRules.Scale(R.Size, heat, J) * px
	entry.thickness, entry.transparency = JuiceRules.Scale(R.Thickness, heat, J) * px, R.Transparency
	entry.stroke.Color = colour
	entry.obj.Position = UDim2.fromOffset(at.X, at.Y)
	entry.obj.Size = UDim2.fromOffset(entry.from, entry.from)
	entry.obj.Visible = true
	local count = JuiceRules.Count(R.Sparkles, heat, J, Effects.Reduced(), 0)
	local turn = math.random() * math.pi * 2
	for i = 1, count do
		local angle = turn + (i - 1) / count * math.pi * 2 + (math.random() - 0.5) * 0.6
		local reach = R.SparkleReach * px * (0.7 + math.random() * 0.5)
		fly(at, Vector2.new(math.cos(angle), math.sin(angle)) * reach / R.Seconds, {
			Colour = colour:Lerp(Color3.new(1, 1, 1), R.White),
			Size = R.SparkleSize * px * (0.7 + math.random() * 0.5),
			Life = R.Seconds * (0.9 + math.random() * 0.4),
		})
	end
	-- the star burst: tiny stars and snowflakes popping out of the click in its colour (none with reduced effects)
	local S = J.Stars
	local stars = JuiceRules.StarCount(heat, J, Effects.Reduced(), UIKit.TouchLayout())
	local tint = colour
	local flakes = math.floor(stars * S.Snowflakes + 0.5)
	local spin = math.random() * math.pi * 2
	for i = 1, stars do
		local angle = spin + (i - 1) / stars * math.pi * 2 + (math.random() - 0.5) * 0.5
		local reach = S.Reach * px * (0.75 + math.random() * 0.4)
		local life = S.Seconds * (0.85 + math.random() * 0.3)
		local size = S.Size * px * (0.8 + math.random() * 0.4)
		fly(at, Vector2.new(math.cos(angle), math.sin(angle)) * reach / life, {
			Image = if i <= flakes then SNOWFLAKE else STAR,
			Colour = tint,
			Size = size,
			EndSize = size * 0.45,
			Life = life,
			FadeFrom = 0.5,
			Ease = true,
		})
	end
	-- crystal pops: one or two tiny crystals hop out of the click, bounce once and fade (one with reduced effects)
	local P = J.Pops
	local pops = if CRYSTAL then JuiceRules.PopCount(J, Effects.Reduced(), UIKit.TouchLayout(), math.random()) else 0
	local side = if math.random() < 0.5 then -1 else 1
	for _ = 1, pops do
		side = -side
		local size = P.Size * px * (0.85 + math.random() * 0.3)
		fly(at, Vector2.new(side * P.Side * px * (0.6 + math.random() * 0.6), -P.Up * px * (0.8 + math.random() * 0.35)), {
			Image = CRYSTAL,
			Size = size,
			EndSize = size * 0.8,
			Life = P.Seconds * (0.9 + math.random() * 0.2),
			Gravity = P.Gravity * px,
			Floor = at.Y + P.Floor * px,
			Keep = P.Bounce,
			FadeFrom = 0.6,
			Spin = (math.random() - 0.5) * 500,
		})
	end
	Juice.Spend(started)
end

-- 2. Crystals to the counter ---------------------------------------------------------------------------------------

local counterIcon: GuiObject? = nil
local counterBump: ((number) -> ())? = nil
-- HUD.client: the counter's crystal (where the shards land) and its bump (strength: how much bigger it swells).
function Juice.SetCounter(icon: GuiObject, bump: (number) -> ())
	counterIcon, counterBump = icon, bump
end

local shards = {} -- { obj, born, from, out, weight, turn }; born = nil when free
local function counterAt(): Vector2?
	if not counterIcon or not counterIcon.Parent then
		return nil
	end
	-- (the HUD and this screen share the same coordinates: neither ignores the top bar's inset)
	return counterIcon.AbsolutePosition + counterIcon.AbsoluteSize / 2
end

function Juice.Crystals(at: Vector2, hit)
	if not Juice.Enabled() or not gui.Enabled or not CRYSTAL or not counterAt() then
		return
	end
	local started = os.clock()
	local C = J.Crystals
	local wanted = JuiceRules.Count(C.PerHit, heat, J, Effects.Reduced(), 1)
	if hit and (hit.Crescendo or hit.Finisher) then
		wanted += C.PerHit -- (the peak: twice the shards)
	end
	local flying = 0
	for _, shard in shards do
		if shard.born then
			flying += 1
		end
	end
	local new, merged = JuiceRules.Merge(flying, wanted, C.Max)
	local px = UIKit.HudPx()
	for _ = 1, new do
		local entry = nil
		for _, shard in shards do
			if not shard.born then
				entry = shard
				break
			end
		end
		if not entry then
			local image = Instance.new("ImageLabel")
			image.Name = "CrystalShard"
			image.BackgroundTransparency = 1
			image.AnchorPoint = Vector2.new(0.5, 0.5)
			image.Image = CRYSTAL
			image.ZIndex = 3
			image.Parent = root
			entry = { obj = image }
			table.insert(shards, entry)
		end
		local angle = -math.pi / 2 + (math.random() - 0.5) * 2.4 -- (mostly up and to the sides)
		entry.born, entry.from = started, at
		entry.out = at + Vector2.new(math.cos(angle), math.sin(angle)) * C.BurstReach * px * (0.6 + math.random() * 0.6)
		entry.weight, entry.turn = 1, (math.random() - 0.5) * 540
		entry.obj.ImageColor3 = Color3.new(1, 1, 1):Lerp(JuiceRules.Colour(heat, J), 0.25 * heat)
		entry.obj.Visible = true
	end
	-- (past the cap: the youngest shards in the air take the rest, a little bigger each)
	for _ = 1, merged do
		local youngest = nil
		for _, shard in shards do
			if shard.born and shard.weight < C.MergeGrow and (not youngest or shard.born > youngest.born) then
				youngest = shard
			end
		end
		if not youngest then
			break
		end
		youngest.weight = math.min(C.MergeGrow, youngest.weight + 0.2)
	end
	Juice.Spend(started)
end

local function stepShards(now: number)
	local C = J.Crystals
	local target = nil
	local px = UIKit.HudPx()
	for _, entry in shards do
		local born = entry.born
		if born then
			target = target or counterAt() or entry.out
			local age = now - born
			local image = entry.obj
			local size = JuiceRules.Scale(C.Size, heat, J) * px * (1 + (entry.weight - 1) * 0.6)
			local at, scale
			if age < C.Burst then
				local t = age / math.max(C.Burst, 1e-3)
				at = entry.from:Lerp(entry.out, 1 - (1 - t) ^ 2)
				scale = 0.5 + 0.5 * t
			else
				local t = (age - C.Burst) / math.max(C.Seconds, 1e-3)
				if t >= 1 then
					entry.born = nil
					image.Visible = false
					if counterBump then
						counterBump(C.Bump * entry.weight)
					end
					continue
				end
				local eased = t * t * (3 - 2 * t)
				at = JuiceRules.Arc(entry.out, target, C.Arc, eased)
				scale = 1 + (C.EndSize - 1) * eased
			end
			image.Position = UDim2.fromOffset(at.X, at.Y)
			image.Size = UDim2.fromOffset(size * scale, size * scale)
			image.Rotation = entry.turn * age
		end
	end
end

-- 3. The frost edge glow --------------------------------------------------------------------------------------------

-- Four soft bands, one on each edge: solid at the edge, fading to nothing inward (a fixed gradient; the strength is
-- the frame's own transparency, so a change costs no new gradient).
local edges = {}
for _, side in { "Left", "Right", "Top", "Bottom" } do
	local band = Instance.new("Frame")
	band.Name = "Edge" .. side
	band.BorderSizePixel = 0
	band.BackgroundColor3 = J.Cold
	band.BackgroundTransparency = 1
	band.Visible = false
	band.ZIndex = 1
	band.AnchorPoint = if side == "Right" then Vector2.new(1, 0) elseif side == "Bottom" then Vector2.new(0, 1) else Vector2.zero
	band.Position = if side == "Right" then UDim2.fromScale(1, 0) elseif side == "Bottom" then UDim2.fromScale(0, 1) else UDim2.fromScale(0, 0)
	band.Parent = root
	local fade = Instance.new("UIGradient")
	fade.Rotation = if side == "Left" then 0 elseif side == "Right" then 180 elseif side == "Top" then 90 else 270
	fade.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.35, 0.55),
		NumberSequenceKeypoint.new(0.7, 0.88),
		NumberSequenceKeypoint.new(1, 1),
	})
	fade.Parent = band
	edges[side] = band
end
local glowShown = 1 -- the transparency drawn now (1: none)
local glowColour = J.Cold

local function stepEdgeGlow(now: number, dt: number)
	local E = J.EdgeGlow
	local flare = 0
	if not Effects.Reduced() and now - flareAt < E.FlareSeconds then
		flare = 1 - ((now - flareAt) / E.FlareSeconds) ^ 2
	end
	local target = JuiceRules.EdgeGlow(glowOn, glowHeat, flare, E)
	if glowOn and target < 1 then
		target += E.Breathe * math.sin(now * (3 + 4 * glowHeat))
	end
	local seconds = if target > glowShown then E.Fade else E.Rise
	glowShown += (target - glowShown) * math.min(1, dt / math.max(seconds, 1e-3) * 3)
	local colour = JuiceRules.Colour(math.max(glowHeat, flare), J)
	glowColour = glowColour:Lerp(colour, math.min(1, dt * 10))
	local visible = glowShown < 0.995
	local viewport = root.AbsoluteSize
	local depth = math.min(viewport.X, viewport.Y) * E.Width
	for side, band in edges do
		band.Visible = visible
		if visible then
			band.BackgroundTransparency = math.clamp(glowShown, 0, 1)
			band.BackgroundColor3 = glowColour
			band.Size = if side == "Left" or side == "Right" then UDim2.new(0, depth, 1, 0) else UDim2.new(1, 0, 0, depth)
		end
	end
end

-- 4. Speed lines ----------------------------------------------------------------------------------------------------

local lines = {} -- { obj, born, from, direction }; born = nil when free
local lineCarry, chopSince = 0, nil

local function newLine()
	local frame = Instance.new("Frame")
	frame.Name = "SpeedLine"
	frame.BorderSizePixel = 0
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Visible = false
	frame.ZIndex = 1
	frame.Parent = root
	local fade = Instance.new("UIGradient") -- (bright at its inner tip, fading back towards the edge)
	fade.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.7, 0.2), NumberSequenceKeypoint.new(1, 0) })
	fade.Parent = frame
	local entry = { obj = frame, fade = fade }
	table.insert(lines, entry)
	return entry
end

local function spawnLine(now: number, size: Vector2, colour: Color3)
	local L = J.SpeedLines
	local entry = nil
	local alive = 0
	for _, line in lines do
		if line.born then
			alive += 1
		elseif not entry then
			entry = line
		end
	end
	if alive >= L.Max then
		return
	end
	entry = entry or newLine()
	-- a point on the edge, heading towards the middle
	local side = math.random(1, 4)
	local from = if side == 1 then Vector2.new(0, math.random() * size.Y)
		elseif side == 2 then Vector2.new(size.X, math.random() * size.Y)
		elseif side == 3 then Vector2.new(math.random() * size.X, 0)
		else Vector2.new(math.random() * size.X, size.Y)
	local centre = size / 2
	entry.direction = (centre - from).Unit
	entry.from, entry.born = from, now
	entry.reach = (centre - from).Magnitude * L.Depth -- (its inner end never goes deeper)
	entry.obj.BackgroundColor3 = colour
	entry.obj.Rotation = math.deg(math.atan2(entry.direction.Y, entry.direction.X))
	entry.obj.Visible = true
end

local function stepSpeedLines(now: number, dt: number)
	local L = J.SpeedLines
	local chopping = PickSwing.Chopping() and not Effects.Reduced()
	if chopping then
		chopSince = chopSince or now
		local size = root.AbsoluteSize
		lineCarry += dt * JuiceRules.Scale(L.Rate, heat, J)
		local colour = Color3.new(1, 1, 1):Lerp(JuiceRules.Colour(heat, J), 0.5)
		while lineCarry >= 1 do
			lineCarry -= 1
			spawnLine(now, size, colour)
		end
	else
		chopSince, lineCarry = nil, 0
	end
	local fadeIn = if chopSince then math.clamp((now - chopSince) / math.max(L.FadeIn, 1e-3), 0, 1) else 1
	local px = UIKit.HudPx()
	for _, entry in lines do
		if entry.born then
			local t = (now - entry.born) / L.Seconds
			if t >= 1 then
				entry.born = nil
				entry.obj.Visible = false
			else
				local length = L.Length * px
				local travel = math.min(L.Travel * px * t, math.max(0, entry.reach - length / 2))
				local at = entry.from + entry.direction * (travel + length / 2 - length * 0.5 * (1 - t))
				entry.obj.Position = UDim2.fromOffset(at.X, at.Y)
				entry.obj.Size = UDim2.fromOffset(length, L.Thickness * px)
				local alpha = math.sin(t * math.pi) * fadeIn
				entry.obj.BackgroundTransparency = 1 - (1 - L.Transparency) * alpha
			end
		end
	end
end

-- 13. The trail ----------------------------------------------------------------------------------------------------

-- While you tap fast (Trail.Rate a second, and Linger after), rainbow sparkles follow the cursor or finger: one every
-- Spacing px it moves, a few a second while it holds still. A jump (a finger lifted and put down elsewhere) starts
-- afresh, never drawing a line across the screen.
local trailFrom: Vector2? = nil
local trailCarry, idleCarry, trailUntil, trailHue = 0, 0, -math.huge, 0

local function stepTrail(now: number, dt: number)
	local T = J.Trail
	if not gui.Enabled or Effects.Reduced() or not pointer or UIKit.UsingGamepad() then
		trailFrom = nil
		return
	end
	if tapRate(now) >= T.Rate then
		trailUntil = now + T.Linger
	end
	if now > trailUntil then
		trailFrom = nil
		return
	end
	local px = UIKit.HudPx()
	local to = pointer :: Vector2
	local from = trailFrom or to
	trailFrom = to
	local size = root.AbsoluteSize
	local moved = (to - from).Magnitude
	if moved > math.min(size.X, size.Y) * 0.4 then
		from, trailCarry, moved = to, 0, 0
	end
	local phone = UIKit.TouchLayout()
	local spacing = (if phone then math.max(J.Phone.TrailSpacing, T.Spacing) else T.Spacing) * px
	local points
	points, trailCarry = JuiceRules.TrailPoints(from, to, spacing, trailCarry, T.PerFrame)
	if #points == 0 and moved < 1 then
		-- holding still: a few a second, fewer on a phone (as its spacing is wider)
		idleCarry = math.min(idleCarry + dt * T.Idle * T.Spacing * px / spacing, 1.5)
		if idleCarry >= 1 then
			idleCarry -= 1
			points = { to + Vector2.new(math.random() - 0.5, math.random() - 0.5) * 16 * px }
		end
	end
	for _, point in points do
		trailHue = (trailHue + spacing / px / 100 * T.Hue) % #J.Rainbow.Colours
		local spark = T.Size * px * (0.8 + math.random() * 0.4)
		fly(point, Vector2.new(math.random() - 0.5, math.random() - 0.5) * 40 * px, {
			Colour = JuiceRules.Rainbow(hue + trailHue, J.Rainbow.Colours),
			Size = spark,
			EndSize = spark * 0.2,
			Life = T.Seconds * (0.8 + math.random() * 0.4),
			FadeFrom = 0.25,
		})
	end
end

-- 9. The Crescendo burst -------------------------------------------------------------------------------------------

-- The bloom pulse: the Lighting's own BloomEffect, its Intensity raised by our share and lowered again; only our share
-- is ever taken off (if the day-night look sets the bloom meanwhile, ours is simply forgotten).
local bloomAt, bloomAdded, bloomWritten = -math.huge, 0, nil
local function stepBloom(now: number)
	local bloom = Lighting:FindFirstChildOfClass("BloomEffect")
	if not bloom then
		bloomAdded = 0
		return
	end
	if bloomWritten and math.abs(bloom.Intensity - bloomWritten) > 1e-4 then
		bloomAdded = 0 -- (someone else set it: our share went with it)
	end
	local C = J.Crescendo
	local t = (now - bloomAt) / math.max(C.BloomSeconds, 1e-3)
	local want = if t >= 0 and t < 1 then C.Bloom * math.sin(math.min(t * 4, 1) * math.pi / 2) * (1 - t) ^ 2 else 0
	if want ~= bloomAdded then
		bloom.Intensity = math.max(0, bloom.Intensity + want - bloomAdded)
		bloomAdded = want
		bloomWritten = bloom.Intensity
	end
end

local CONFETTI = { Color3.fromRGB(255, 211, 77), Color3.fromRGB(255, 245, 210), Color3.fromRGB(170, 230, 255), Color3.fromRGB(255, 181, 71) }

function Juice.CrescendoBurst(at: Vector2?, big: boolean?)
	if not Juice.Enabled() or not gui.Enabled then
		return
	end
	local started = os.clock()
	local C, px = J.Crescendo, UIKit.HudPx()
	local size = root.AbsoluteSize
	at = at or blockOnScreen() or size / 2
	flareAt = started -- (the edge glow flares full gold: it was set by the streak too, this keeps them in step)
	local entry = ring(J.Ripple.Max + 2)
	entry.born, entry.life = started, C.RingSeconds * (if big then 1.2 else 1)
	entry.from, entry.to = 40 * px, size.Magnitude * C.Ring * (if big then 1.25 else 1)
	entry.thickness, entry.transparency = C.RingThickness * px, C.RingTransparency
	entry.stroke.Color = J.Warm
	entry.obj.Position = UDim2.fromOffset(at.X, at.Y)
	entry.obj.Size = UDim2.fromOffset(entry.from, entry.from)
	entry.obj.Visible = true
	if Effects.Reduced() then
		Juice.Spend(started)
		return
	end
	bloomAt = started
	local count = if big then C.BigConfetti else C.Confetti
	for _ = 1, count do
		local from = Vector2.new(math.random() * size.X, -math.random() * size.Y * 0.15)
		local life = C.ConfettiSeconds * (0.7 + math.random() * 0.5)
		local fall = size.Y * (0.55 + math.random() * 0.5) / life
		fly(from, Vector2.new((math.random() - 0.5) * 120 * px, fall * 0.6), {
			Image = SNOWFLAKE,
			Colour = CONFETTI[math.random(1, #CONFETTI)],
			Size = C.ConfettiSize * px * (0.6 + math.random() * 0.7),
			EndSize = C.ConfettiSize * px * 0.5,
			Life = life,
			Gravity = fall * 0.8 / life,
			Spin = (math.random() - 0.5) * 300,
			FadeFrom = 0.65,
		})
	end
	Juice.Spend(started)
end

-- The frame ---------------------------------------------------------------------------------------------------------

local function hudShown(): boolean
	local hud = player.PlayerGui:FindFirstChild("HUD")
	return hud == nil or (hud:IsA("ScreenGui") and hud.Enabled)
end

RunService.RenderStepped:Connect(function(dt)
	local started = os.clock()
	gui.Enabled = Juice.Enabled() and not UIKit.AnyWindowOpen() and hudShown()
	stepSprites(started)
	stepRings(started)
	stepShards(started)
	stepEdgeGlow(started, dt)
	stepSpeedLines(started, dt)
	stepTrail(started, dt)
	stepBloom(started)
	Juice.Spend(started)
	publishCost()
end)

return Juice
