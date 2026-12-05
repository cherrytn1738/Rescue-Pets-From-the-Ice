--[[
ToolAura (client): the held aura on every player's tool (docs/GAME_DESIGN.md, "The tools' look"; IceLooks.ToolAuras,
IceLooks.ToolAuraRules), so a tool shows its owner's progress while they walk round, like the buildings' auras.
 * Tiers 1-5 none; 6-10 a subtle aura in the tool's theme; 11-18 a strong one: particles, the glow meshes breathing,
   extras (the Thunder Hammer's arcs, the Aurora Blade's ribbon), and the magic light (ToolFX's MagicLight, one per tool).
 * It flares on every hit (ToolAura.Flare: your taps through ToolFX.Hit, other players' swings at their impact) and on
   the "New tool!" moment.
 * Skins: golden turns every aura colour gold; candy-cane turns it red and white and adds sparkles.
 * Readability: your own tool's particles stop while its head is close to the camera or sits over the screen's centre in
   front of your ice block, so the aura never hides the block or the creature.
 * Cost: other players' tools at half rate within OtherDistance (70 studs), no particles, beams or light beyond; reduced
   effects keeps only the glow meshes (still, no particles, beams or light).
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local EffectsConfig = require(ReplicatedStorage.EffectsConfig)
local IceLooks = require(ReplicatedStorage.IceLooks)
local Effects = require(script.Parent.Effects)

local ToolAura = {}

local RULES = IceLooks.ToolAuraRules
local player = Players.LocalPlayer
local auras = {} -- [tool] = state

local function sequence(colours)
	return ColorSequence.new(colours[1], colours[2])
end

-- The tool's biggest striking mesh (its head or blade): where "Head" emitters emit from.
local function headPart(tool: Tool): BasePart?
	local best, volume = nil, 0
	for _, part in tool:GetDescendants() do
		if part:IsA("MeshPart") and string.sub(part.Name, -6) ~= "Handle" and string.sub(part.Name, -4) ~= "Glow" then
			local v = part.Size.X * part.Size.Y * part.Size.Z
			if v > volume then
				best, volume = part, v
			end
		end
	end
	return best
end

-- A point on the tool in the Handle's space: an anchor attachment (or "Mid", between the trail's ends) plus At.
local function anchorPosition(handle: BasePart, spec): Vector3
	local position
	if spec.Anchor == "Mid" then
		local a, b = handle:FindFirstChild("TrailA"), handle:FindFirstChild("TrailB")
		position = if a and b then (a.Position + b.Position) / 2 else Vector3.zero
	else
		local anchor = handle:FindFirstChild(spec.Anchor or "Tip")
		position = if anchor then anchor.Position else Vector3.zero
	end
	return position + (spec.At or Vector3.zero)
end

-- An attachment at a point of the tool, its +Y along dir (the emitters' Top).
local function pointAt(handle: BasePart, folder: Instance, spec, name: string): Attachment
	local att = Instance.new("Attachment")
	att.Name = name
	local up = (spec.Dir or Vector3.new(0, 1, 0)).Unit
	local side = if math.abs(up.X) < 0.9 then Vector3.xAxis else Vector3.zAxis
	local right = side:Cross(up).Unit
	att.CFrame = CFrame.fromMatrix(anchorPosition(handle, spec), right, up)
	att.Parent = handle
	local tag = Instance.new("ObjectValue") -- (removed with the aura)
	tag.Name = name
	tag.Value = att
	tag.Parent = folder
	return att
end

local function emitter(spec, colours, parent: Instance, grow: number): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = "ToolAura"
	e.Texture = EffectsConfig.Texture(spec.Texture)
	e.Color = sequence(colours)
	e.Rate = spec.Rate
	e.Lifetime = NumberRange.new(spec.Life[1], spec.Life[2])
	local size = if spec.Locked then 1 else grow
	e.Size = NumberSequence.new(spec.Size[1] * size, spec.Size[2] * size)
	e.Speed = NumberRange.new(spec.Speed[1], spec.Speed[2])
	e.SpreadAngle = Vector2.new(spec.Spread or 0, spec.Spread or 0)
	e.Acceleration = Vector3.new(0, -(spec.Gravity or 0), 0)
	e.Drag = spec.Drag or 0
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-(spec.Spin or 0), spec.Spin or 0)
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, spec.Alpha or 0), NumberSequenceKeypoint.new(0.75, math.max(spec.Alpha or 0, 0.2)),
		NumberSequenceKeypoint.new(1, 1) })
	e.LightEmission = spec.Light or 0
	e.LockedToPart = spec.Locked == true
	e.EmissionDirection = Enum.NormalId.Top
	e.Parent = parent
	return e
end

local function remove(tool: Instance)
	local state = auras[tool]
	if not state then
		return
	end
	auras[tool] = nil
	if state.folder.Parent then
		for _, tag in state.folder:GetChildren() do
			if tag:IsA("ObjectValue") and tag.Value then
				tag.Value:Destroy()
			end
		end
		state.folder:Destroy()
	end
	for _, glow in state.glow do
		glow.Transparency = 0
	end
end

-- Builds the aura on a tool (again: a new skin). own: your own tool (the readability rule, full rate).
function ToolAura.Dress(tool: Instance, own: boolean)
	if not tool:IsA("Tool") then
		return
	end
	remove(tool)
	if RunService:IsStudio() and Workspace:GetAttribute("StudioNoToolAura") then
		return -- (Studio: the performance test's "before")
	end
	local tier = tool:GetAttribute("Tier") or 1
	local spec = IceLooks.ToolAuras[tier]
	local handle = tool:FindFirstChild("Handle")
	local head = headPart(tool)
	if tier < RULES.FirstTier or not spec or not handle or not head then
		return
	end
	local skin = tool:GetAttribute("Skin") or ""
	local folder = Instance.new("Folder")
	folder.Name = "ToolAura"
	folder.Parent = tool
	local state = { tool = tool, own = own, folder = folder, emitters = {}, beams = {}, orbits = {}, glow = {}, head = head,
		handle = handle, tier = tier, flareUntil = 0, flare = RULES.HitFlare, arcs = nil, ribbon = nil, nextFlicker = 0,
		light = (handle:FindFirstChild("Tip") or handle):FindFirstChild("MagicLight"), shown = nil }
	local function coloursOf(colours)
		if skin == "Golden" then
			return RULES.Golden
		elseif skin == "CandyCane" then
			return RULES.Candy
		end
		return colours
	end
	local all = table.clone(spec.Emitters or {})
	if skin == "CandyCane" then
		table.insert(all, RULES.CandySparkles)
	end
	for index, e in all do
		local parent: Instance = head
		if e.From == "Point" then
			parent = pointAt(handle, folder, e, "ToolAuraPoint" .. index)
			if e.Orbit then
				local normal = e.Orbit.Normal.Unit
				local a = (if math.abs(normal.X) < 0.9 then Vector3.xAxis else Vector3.yAxis):Cross(normal).Unit
				table.insert(state.orbits, { att = parent, centre = anchorPosition(handle, e), a = a, b = normal:Cross(a),
					radius = e.Orbit.Radius, speed = e.Orbit.Speed })
			end
		end
		local grow = RULES.Grow[tier] or 1
		local made = emitter(e, coloursOf(e.Colours or RULES.Candy), parent, grow)
		local tag = Instance.new("ObjectValue")
		tag.Name = "Emitter"
		tag.Value = made
		tag.Parent = folder
		local rate = if e.Locked then e.Rate else e.Rate * (1 + (grow - 1) * RULES.GrowRate)
		table.insert(state.emitters, { emitter = made, rate = rate, written = -1 })
	end
	local function beam(from: Attachment, to: Attachment, colours, width: number): Beam
		local b = Instance.new("Beam")
		b.Name = "ToolAuraBeam"
		b.Attachment0, b.Attachment1 = from, to
		b.Color = sequence(colours)
		b.Width0, b.Width1 = width, width * 0.6
		b.LightEmission = 0.6
		b.Transparency = NumberSequence.new(0.1)
		b.Segments = 8
		b.FaceCamera = true
		b.Parent = handle
		local tag = Instance.new("ObjectValue")
		tag.Name = "Beam"
		tag.Value = b
		tag.Parent = folder
		table.insert(state.beams, b)
		return b
	end
	local trail = RULES.Trail
	local a0, a1 = handle:FindFirstChild("TrailA"), handle:FindFirstChild("TrailB")
	if tier >= trail.FromTier and a0 and a1 then
		local sparks = IceLooks.ToolSparks[tier] or Color3.new(1, 1, 1)
		local colours = coloursOf({ sparks:Lerp(Color3.new(1, 1, 1), 0.45), sparks })
		local ribbon = Instance.new("Trail")
		ribbon.Name = "ToolAuraTrail"
		-- (only off the striking end's outer part: a trail across a whole long blade swept a sheet over the avatar)
		local from = Instance.new("Attachment")
		from.Name = "ToolAuraTrailFrom"
		from.Position = a0.Position:Lerp(a1.Position, trail.FromShare)
		from.Parent = handle
		local fromTag = Instance.new("ObjectValue")
		fromTag.Name = "TrailFrom"
		fromTag.Value = from
		fromTag.Parent = folder
		ribbon.Attachment0, ribbon.Attachment1 = from, a1
		ribbon.Color = sequence(colours)
		ribbon.Lifetime = trail.Lifetime
		ribbon.MinLength = 0.05
		ribbon.Transparency = NumberSequence.new(trail.Transparency[1], trail.Transparency[2])
		ribbon.WidthScale = NumberSequence.new(trail.Width[1], trail.Width[2])
		ribbon.LightEmission = trail.Light
		ribbon.FaceCamera = true
		ribbon.Parent = handle
		local tag = Instance.new("ObjectValue")
		tag.Name = "Trail"
		tag.Value = ribbon
		tag.Parent = folder
		state.trail = ribbon
	end
	if spec.Arcs then
		local from = pointAt(handle, folder, spec.Arcs.From, "ToolAuraArcA")
		local to = pointAt(handle, folder, spec.Arcs.To, "ToolAuraArcB")
		local colour = coloursOf({ spec.Arcs.Colour, spec.Arcs.Colour })
		state.arcs = { flicker = spec.Arcs.Flicker, list = {} }
		for _ = 1, spec.Arcs.Count do
			table.insert(state.arcs.list, beam(from, to, colour, spec.Arcs.Width))
		end
	end
	if spec.Ribbon then
		local from = pointAt(handle, folder, spec.Ribbon.From, "ToolAuraRibbonA")
		local to = pointAt(handle, folder, spec.Ribbon.To, "ToolAuraRibbonB")
		local ribbon = beam(from, to, coloursOf(spec.Ribbon.Colours), spec.Ribbon.Width)
		ribbon.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(0.3, 0.35),
			NumberSequenceKeypoint.new(0.8, 0.35), NumberSequenceKeypoint.new(1, 1) })
		state.ribbon = { beam = ribbon, wave = spec.Ribbon.Wave }
	end
	if IceLooks.ToolMagic[tier] then
		for _, part in tool:GetDescendants() do
			if part:IsA("BasePart") and string.sub(part.Name, -4) == "Glow" then
				table.insert(state.glow, part)
			end
		end
	end
	if spec.Shift and tool:GetAttribute("Skin") ~= "Golden" then
		-- (the Aurora Scythe's blade: its light cycles through the aurora's colours; the emissive SurfaceAppearance is
		-- tinted, or the part itself where Roblox doesn't take a tint)
		state.shift = { spec = spec.Shift, parts = {} }
		for _, part in tool:GetDescendants() do
			if part:IsA("BasePart") and string.sub(part.Name, -#spec.Shift.Part) == spec.Shift.Part then
				table.insert(state.shift.parts, { part = part, look = part:FindFirstChildOfClass("SurfaceAppearance") })
			end
		end
	end
	auras[tool] = state
	tool.AncestryChanged:Connect(function(_, parent)
		if not parent then
			remove(tool)
		end
	end)
end

-- A flare: every hit ("Hit") and the "New tool!" moment ("NewTool").
function ToolAura.Flare(tool: Instance?, kind: string?)
	local state = tool and auras[tool]
	if state then
		state.flare = if kind == "NewTool" then RULES.NewToolFlare else RULES.HitFlare
		state.flareUntil = os.clock() + state.flare.Seconds
	end
end

-- Your own held tool (ToolFX.Hit flares it on each of your hits).
function ToolAura.Own(): Instance?
	local character = player.Character
	return character and character:FindFirstChild("IceTool")
end

-- Your own tool over your view of the ice: its head's box overlapping your ice block's box on screen, in front of it
-- (the block holds the frozen creature). Only then do its particles stop: never just for being close to the camera.
local function screenBox(camera: Camera, cf: CFrame, size: Vector3): (Vector2?, Vector2?, number)
	local lo, hi, nearest = Vector2.new(math.huge, math.huge), Vector2.new(-math.huge, -math.huge), math.huge
	for _, sx in { -0.5, 0.5 } do
		for _, sy in { -0.5, 0.5 } do
			for _, sz in { -0.5, 0.5 } do
				local point = cf * Vector3.new(size.X * sx, size.Y * sy, size.Z * sz)
				local view, visible = camera:WorldToViewportPoint(point)
				if view.Z > 0 then
					local at = Vector2.new(view.X, view.Y)
					lo, hi = lo:Min(at), hi:Max(at)
					nearest = math.min(nearest, view.Z)
				end
			end
		end
	end
	if lo.X == math.huge then
		return nil, nil, math.huge
	end
	return lo, hi, nearest
end
local function inTheWay(state, camera: Camera): boolean
	local plot = player:GetAttribute("PlotIndex")
	local ice = Workspace:FindFirstChild("ClientIce")
	local viewFolder = ice and plot and ice:FindFirstChild("IceView" .. plot)
	local block = viewFolder and viewFolder:FindFirstChild("IceBlock")
	if not block then
		return false
	end
	local blockLo, blockHi, blockNear = screenBox(camera, block.CFrame, block.Size)
	local headLo, headHi, headNear = screenBox(camera, state.head.CFrame, state.head.Size)
	if not blockLo or not headLo or headNear >= blockNear then
		return false
	end
	local m = RULES.OverlapMargin
	return headHi.X > blockLo.X - m and headLo.X < blockHi.X + m and headHi.Y > blockLo.Y - m and headLo.Y < blockHi.Y + m
end

local function step()
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local now = os.clock()
	local reduced = Effects.Reduced()
	local eye = camera.CFrame.Position
	for tool, state in auras do
		if not state.head.Parent then
			continue
		end
		local near = state.own or (state.handle.Position - eye).Magnitude <= RULES.OtherDistance
		local flareLeft = math.max(0, state.flareUntil - now) / state.flare.Seconds -- 1 at the hit, easing to 0
		local flare = flareLeft * flareLeft
		local live = near and not reduced
		local particles = live and not (state.own and inTheWay(state, camera))
		local root = state.tool.Parent and state.tool.Parent:FindFirstChild("HumanoidRootPart")
		local moving = root and (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude > RULES.Moving.Speed
		local scale = (if state.own then 1 else RULES.OtherRate) * (1 + (state.flare.Rate - 1) * flare)
			* (if moving then RULES.Moving.Rate else 1)
		if state.trail then
			state.trail.Enabled = particles
		end
		for _, item in state.emitters do
			local rate = if particles then item.rate * scale else 0
			if math.abs(rate - item.written) > 0.05 then
				item.written = rate
				item.emitter.Rate = rate
				item.emitter.Enabled = rate > 0
			end
		end
		for _, b in state.beams do
			if not live then
				b.Enabled = false
			end
		end
		if live then
			for _, orbit in state.orbits do
				local angle = now * orbit.speed
				orbit.att.Position = orbit.centre + (orbit.a * math.cos(angle) + orbit.b * math.sin(angle)) * orbit.radius
			end
			if state.arcs and now >= state.nextFlicker then
				state.nextFlicker = now + state.arcs.flicker
				for _, b in state.arcs.list do
					b.Enabled = particles and math.random() < 0.65 + 0.35 * flare
					b.CurveSize0 = (math.random() - 0.5) * 1.4
					b.CurveSize1 = (math.random() - 0.5) * 1.4
				end
			end
			if state.ribbon then
				state.ribbon.beam.Enabled = particles
				state.ribbon.beam.CurveSize0 = state.ribbon.wave * math.sin(now * 1.3)
				state.ribbon.beam.CurveSize1 = state.ribbon.wave * math.cos(now * 1.1)
			end
			if state.shift then
				local colours = state.shift.spec.Colours
				local t = (now / state.shift.spec.Seconds % 1) * #colours
				local index = math.floor(t)
				local colour = colours[index + 1]:Lerp(colours[(index + 1) % #colours + 1], t - index)
				for _, entry in state.shift.parts do
					if not (entry.look and pcall(function()
						entry.look.Color = colour
					end)) then
						entry.part.Color = colour
					end
				end
			end
			if #state.glow > 0 then
				local pulse = RULES.Pulse.Depth * (0.5 + 0.5 * math.sin(now * RULES.Pulse.Speed)) * (1 - flare)
				for _, glow in state.glow do
					glow.Transparency = pulse
				end
			end
		elseif #state.glow > 0 and state.glow[1].Transparency ~= 0 then
			for _, glow in state.glow do
				glow.Transparency = 0 -- (reduced effects or far away: the glow stays, still)
			end
		end
		local light = state.light
		if light and light.Parent then
			local magic = IceLooks.ToolMagic[state.tier]
			light.Enabled = live
			if live and magic then
				light.Brightness = magic.Light[2] * (1 + (state.flare.Light - 1) * flare)
			end
		end
	end
end

function ToolAura.Start()
	RunService.RenderStepped:Connect(step)
end

-- (the specs and the review: what a tool's aura holds)
function ToolAura.StateOf(tool: Instance)
	return auras[tool]
end

return ToolAura
