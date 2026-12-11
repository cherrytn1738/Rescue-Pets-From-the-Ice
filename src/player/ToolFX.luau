--[[
ToolFX (client): the tools' extras (docs/GAME_DESIGN.md, "The tools' look"), on every player's tool.
 * A swing's extras: the smear on every tool (ToolFX.Smear: from the strike's start to just after the contact, between
   the Tip and a point down the handle, stronger by tier), the ribbon trail during the slash (the swords, and every
   magical tool, on top; in the tier's spark colour) and a drill's bit spinning on the hit. Your own swings call ToolFX.Trail / ToolFX.SpinBit from PickSwing; other players'
   swings are seen through their Animator (AnimationPlayed fires on every client for a character's animations, which
   replicate from its owner), so everyone sees them with no network traffic of ours.
 * Their contact (SWING_SPEC section 11): the swing's "Contact" marker (or, if a marker never comes, its ImpactAt),
   once per swing (its Heavy blend plays two tracks), hands the hit to ToolFX.OnOtherContact's callback (TapFeedback:
   the chips and the impact): callback(character, tool, familyName, tier, chop, finisher). Their finisher's hit-stop
   plays here too, at the marker (hitStop: the stop replicates late and short).
 * The magical tiers (IceLooks.ToolMagic): a soft light in the tool's colour; tiers 6-18 a themed hit effect at the
   strike (ToolFX.Hit, from TapFeedback: IceLooks.MagicHits, IceLooks.ToolHit) and the held aura (ToolAura), which
   flares on every hit and on the "New tool!" moment.
 * Your new tool: the "New tool! <name>" banner with the tool spinning in it (Banners: it waits its turn and never
   takes input, so tapping goes on), and a flash on the tool as it appears in your hand.
Reduced effects keeps the tools and drops the trail, the light, the hit effects and the flash's sparkles.
]]
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local EffectsConfig = require(ReplicatedStorage.EffectsConfig)
local IceLooks = require(ReplicatedStorage.IceLooks)
local SwingConfig = require(ReplicatedStorage.SwingConfig)
local SwingAnimations = require(ReplicatedStorage.SwingAnimations)
local SwingRules = require(ReplicatedStorage.SwingRules)
local UpgradeConfig = require(ReplicatedStorage.UpgradeConfig)
local Banners = require(script.Parent.Banners)
local ClientState = require(script.Parent.ClientState)
local Effects = require(script.Parent.Effects)
local ToolAura = require(script.Parent.ToolAura)

local ToolFX = {}

ToolFX.ToolName = "IceTool" -- (PickService's name for the held tool)

local player = Players.LocalPlayer
local WHITE = Color3.new(1, 1, 1)
local GOLD = Color3.fromRGB(255, 200, 60)

local function tierOf(tool: Instance): number
	return tool:GetAttribute("Tier") or 1
end

-- The tool's colour: its tier's sparks (gold with the golden skin).
function ToolFX.Colour(tool: Instance): Color3
	if tool:GetAttribute("Skin") == "Golden" then
		return GOLD
	end
	return IceLooks.ToolSparks[tierOf(tool)] or WHITE
end

-- Does this tool draw a trail when it swings: a sword, or any magical tool.
function ToolFX.HasTrail(tool: Instance, family): boolean
	return family.Trail == true or IceLooks.ToolMagic[tierOf(tool)] ~= nil
end

-- The swing's trail: on from the top of the wind-up to just after the strike. startAt: where the swing started in its
-- animation (seconds); speed: its playback speed; current(): is this swing still the one playing (a swing that's been
-- cut into leaves the trail to the next one).
function ToolFX.Trail(tool: Instance, family, startAt: number, speed: number, current: () -> boolean)
	local swingTrail = tool:FindFirstChild("SwingTrail", true)
	if not swingTrail or not swingTrail:IsA("Trail") or Effects.Reduced() then
		return
	end
	local colour = ToolFX.Colour(tool)
	swingTrail.Color = ColorSequence.new(colour:Lerp(WHITE, 0.4), colour)
	local on = math.max(0, family.WindUpEnd - startAt) / speed
	local off = (family.ImpactAt + SwingConfig.Trail.AfterImpact - startAt) / speed
	task.delay(on, function()
		if current() and swingTrail.Parent then
			swingTrail.Enabled = true
		end
	end)
	task.delay(off, function()
		if current() and swingTrail.Parent then
			swingTrail.Enabled = false
		end
	end)
end

-- The smear (SWING_SPEC section 5): every tool's downswing trail, made on the tool the first time it swings (so the
-- place's templates don't change): a Trail between the Tip and SmearBase, a point on the handle's axis at
-- SwingConfig.Smear.Base x the tip's height above the grip. On from the strike's start to AfterContact seconds after the
-- contact, in the tool's spark colour; its start transparency and lifetime by the tier's weight (SwingRules.Curve).
local smearTurn = {} -- [trail] = the swing that turned it on last (a newer swing's smear is never turned off early)
local function smearOf(tool: Instance): Trail?
	local handle = tool:FindFirstChild("Handle")
	local tip = handle and handle:FindFirstChild("Tip")
	if not tip or not tip:IsA("Attachment") then
		return nil
	end
	local base = handle:FindFirstChild("SmearBase")
	if not base then
		base = Instance.new("Attachment")
		base.Name = "SmearBase"
		base.Parent = handle
	end
	base.Position = Vector3.new(0, tip.Position.Y * SwingConfig.Smear.Base, 0)
	local trail = handle:FindFirstChild("Smear")
	if not trail then
		trail = Instance.new("Trail")
		trail.Name = "Smear"
		trail.Attachment0, trail.Attachment1 = tip, base
		trail.Enabled = false
		trail.MinLength = 0.03
		trail.Parent = handle
	end
	return trail
end

function ToolFX.Smear(tool: Instance, family, startAt: number, speed: number, current: () -> boolean)
	if Effects.Reduced() then
		return
	end
	local trail = smearOf(tool)
	if not trail then
		return
	end
	local settings = SwingConfig.Smear
	local curve = SwingRules.Curve(tierOf(tool))
	trail.Color = ColorSequence.new(ToolFX.Colour(tool))
	trail.Transparency = NumberSequence.new(math.clamp(curve.SmearTransparency, 0, 1), 1)
	trail.Lifetime = curve.SmearLifetime
	trail.WidthScale = NumberSequence.new(settings.WidthScale[1], settings.WidthScale[2])
	trail.LightEmission = settings.LightEmission
	local turn = {}
	local on = math.max(0, family.WindUpEnd - startAt) / speed
	local off = math.max(0, family.ImpactAt - startAt) / speed + settings.AfterContact
	task.delay(on, function()
		if current() and trail.Parent then
			smearTurn[trail] = turn
			trail.Enabled = true
		end
	end)
	task.delay(off, function()
		if smearTurn[trail] == turn and trail.Parent then
			trail.Enabled = false
			smearTurn[trail] = nil
		end
	end)
end

-- A drill's bit spinning after the hit, slowing to a stop: the tool's BitJoint (a Weld whose C0 sits on the bit's
-- axis) turned about Y on this client only.
local spinning = {}
function ToolFX.SpinBit(tool: Instance)
	local joint = tool:FindFirstChild("BitJoint", true)
	if not joint or not joint:IsA("Weld") then
		return
	end
	local spin = spinning[joint]
	if spin then
		spin.left = SwingConfig.BitSpin.Seconds
		return
	end
	spin = { left = SwingConfig.BitSpin.Seconds, angle = 0, base = joint.C0 }
	spinning[joint] = spin
	local connection
	connection = RunService.RenderStepped:Connect(function(dt)
		spin.left -= dt
		if not joint.Parent or spin.left <= 0 then
			joint.C0 = spin.base
			connection:Disconnect()
			spinning[joint] = nil
			return
		end
		spin.angle += SwingConfig.BitSpin.Speed * (spin.left / SwingConfig.BitSpin.Seconds) * dt
		joint.C0 = spin.base * CFrame.Angles(0, spin.angle, 0)
	end)
end

-- The magical tools' hit effects ----------------------------------------------------------------------------

local hitEmitters = {} -- [kind] = { holder, burst, flash }

local function emitterFor(kind: string)
	local made = hitEmitters[kind]
	if made and made.holder.Parent then
		return made
	end
	local spec = IceLooks.MagicHits[kind]
	local holder = Instance.new("Attachment")
	holder.Name = "MagicHit" .. kind
	holder.Parent = workspace.Terrain
	local burst = Instance.new("ParticleEmitter")
	burst.Name = "Burst"
	burst.Texture = EffectsConfig.Texture(spec.Texture)
	burst.Color = ColorSequence.new(spec.Colours[1], spec.Colours[2])
	burst.Rate = 0
	burst.EmissionDirection = Enum.NormalId.Top
	burst.SpreadAngle = Vector2.new(spec.Spread, spec.Spread)
	burst.Speed = NumberRange.new(spec.Speed[1], spec.Speed[2])
	burst.Size = NumberSequence.new(spec.Size[1], spec.Size[2])
	burst.Lifetime = NumberRange.new(spec.Life[1], spec.Life[2])
	burst.Acceleration = Vector3.new(0, -spec.Gravity, 0)
	burst.Drag = 2
	burst.Rotation = NumberRange.new(0, 360)
	burst.RotSpeed = NumberRange.new(-spec.Spin, spec.Spin)
	burst.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.7, 0.15), NumberSequenceKeypoint.new(1, 1) })
	burst.LightEmission = spec.Light
	burst.Brightness = 2
	burst.ZOffset = 1
	burst.Parent = holder
	local flash
	if spec.Flash then
		flash = Instance.new("ParticleEmitter")
		flash.Name = "Flash"
		flash.Texture = EffectsConfig.Texture("SoftGlow")
		flash.Color = ColorSequence.new(spec.Colours[1])
		flash.Rate = 0
		flash.Speed = NumberRange.new(0)
		flash.Lifetime = NumberRange.new(spec.Flash[2])
		flash.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, spec.Flash[1] * 0.4), NumberSequenceKeypoint.new(0.3, spec.Flash[1]),
			NumberSequenceKeypoint.new(1, 0) })
		flash.Transparency = NumberSequence.new(0.2, 1)
		flash.LightEmission = 1
		flash.ZOffset = 1.5
		flash.Parent = holder
	end
	made = { holder = holder, burst = burst, flash = flash, count = spec.Count or 10 }
	hitEmitters[kind] = made
	return made
end

-- The tier's hit effect where your tap struck (out: the way the chips fly), and your tool's aura flaring.
function ToolFX.Hit(tier: number, at: Vector3, out: Vector3)
	local kind = IceLooks.ToolHit(tier)
	if not kind or Effects.Reduced() then
		return
	end
	ToolAura.Flare(ToolAura.Own(), "Hit")
	local made = emitterFor(kind)
	-- the holder's +Y (the emitters' Top) along `out`
	made.holder.WorldCFrame = CFrame.lookAt(at, at + out) * CFrame.Angles(-math.pi / 2, 0, 0)
	made.burst:Emit(made.count)
	if made.flash then
		made.flash:Emit(1)
	end
end

-- The magical tiers' light ---------------------------------------------------------------------------------

local function dress(tool: Instance, own: boolean?)
	if not tool:IsA("Tool") then
		return
	end
	local magic = IceLooks.ToolMagic[tierOf(tool)]
	local handle = tool:FindFirstChild("Handle")
	if not handle then
		return
	end
	local holder = handle:FindFirstChild("Tip") or handle -- (the striking end: the glowing pieces)
	local light = holder:FindFirstChild("MagicLight")
	if magic and not light then
		light = Instance.new("PointLight")
		light.Name = "MagicLight"
		light.Shadows = false
		light.Parent = holder
	end
	if light then
		light.Color = ToolFX.Colour(tool)
		light.Range = if magic then magic.Light[1] else 0
		light.Brightness = if magic then magic.Light[2] else 0
		light.Enabled = magic ~= nil and not Effects.Reduced()
	end
	ToolAura.Dress(tool, own == true) -- (after the light: the aura drives it)
end

-- Other players' swings, through their Animator -------------------------------------------------------------

local variantOf = {} -- [animation id] = variant name (the new uploads, and the old ones a player falls back on: PickSwing)
for _, list in { SwingConfig.AnimationIds.Old, SwingConfig.AnimationIds.R15 } do
	for name, id in list do
		if id > 0 then
			variantOf["rbxassetid://" .. id] = name
		end
	end
end
-- Studio: the animations every client builds from the poses (SwingAnimations.StudioBuilt: the same ids everywhere)
local studioNamed = false
local function nameOf(animation: Animation): string?
	if not studioNamed then
		studioNamed = true
		for name, id in SwingAnimations.StudioBuilt() do
			variantOf[id] = name
		end
	end
	return variantOf[animation.AnimationId]
end
local swingOf = {} -- [variant] = the family it belongs to (its Heavy set and fast chops too: the same timeline as theirs)
local chopOf = {} -- [fast chop] = its family's chop timeline
local finisherOf = {} -- [finisher] = its family, on the finisher's timeline
local familyNameOf = {} -- [family or its timeline] = the family's name
for familyName, family in SwingConfig.Families do
	familyNameOf[family] = familyName
	for _, swing in { family, family.Heavy } do
		for _, variant in swing.Variants do
			swingOf[variant] = family
		end
	end
	chopOf[family.Fast.Left], chopOf[family.Fast.Right] = family.Fast, family.Fast
	familyNameOf[family.Fast] = familyName
	if family.Finisher then
		local timeline = setmetatable({ WindUpEnd = family.Finisher.WindUpEnd, ImpactAt = family.Finisher.ImpactAt }, { __index = family })
		finisherOf[family.Finisher.Name] = timeline
		familyNameOf[timeline] = familyName
	end
end

local otherContact = nil -- TapFeedback's: (character, tool, familyName, tier, chop, finisher)
function ToolFX.OnOtherContact(callback)
	otherContact = callback
end
local lastContact = {} -- [character] = os.clock() of its last contact handed on (one per swing: the Heavy blend's two tracks)
-- Studio: a BindableEvent under this module, fired at each other player's contact (character name, variant, by its
-- marker?, the track's speed just after: their hit-stop replicating), for the 2-player test.
local contactProbe = nil
if RunService:IsStudio() then
	contactProbe = Instance.new("BindableEvent")
	contactProbe.Name = "OtherContact"
	contactProbe.Parent = script
end

-- Another player's finisher: this screen plays its hit-stop itself at the Contact marker (their own AdjustSpeed(0)
-- replicates late and for a frame at most): the finisher and its stance held still for the finisher's hit-stop at
-- that tier (SwingRules.FinisherTiming), then back to the speed each had.
local function hitStop(animator: Animator, timeline, tool: Instance)
	local familyName = familyNameOf[timeline]
	local family = familyName and SwingConfig.Families[familyName]
	if not family or not family.Finisher then
		return
	end
	local tier = tool:GetAttribute("Tier")
	local seconds = SwingRules.FinisherTiming(familyName, if type(tier) == "number" then tier else 1).HitStop
	local held = {}
	for _, playing in animator:GetPlayingAnimationTracks() do
		local name = playing.Animation and (nameOf(playing.Animation) or playing.Animation.Name)
		if name == family.Finisher.Name or name == family.Finisher.Stance then
			held[playing] = playing.Speed
			playing:AdjustSpeed(0)
		end
	end
	task.delay(seconds, function()
		for playing, speed in held do
			if playing.IsPlaying and playing.Speed == 0 then
				playing:AdjustSpeed(if speed > 0 then speed else 1)
			end
		end
	end)
end

local lastSwing = {} -- [character] = os.clock() of its latest swing
local function watchSwings(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	local animator = humanoid and humanoid:WaitForChild("Animator", 10)
	if not animator then
		return
	end
	animator.AnimationPlayed:Connect(function(track: AnimationTrack)
		local animation = track.Animation
		-- (by its uploaded id, or in Studio its build's; your own Animations, in the Studio stand-ins, by their name)
		local variant = animation and (nameOf(animation) or animation.Name)
		local family = variant and (swingOf[variant] or chopOf[variant] or finisherOf[variant])
		local tool = character:FindFirstChild(ToolFX.ToolName)
		if not family or not tool then
			return
		end
		local started = os.clock()
		lastSwing[character] = started
		local current = function()
			return lastSwing[character] == started
		end
		local speed = math.max(track.Speed, 0.1)
		local startAt = math.clamp(track.TimePosition, 0, family.WindUpEnd)
		if ToolFX.HasTrail(tool, family) then
			ToolFX.Trail(tool, family, startAt, speed, current)
		end
		ToolFX.Smear(tool, family, startAt, speed, current)
		task.delay(math.max(0, family.ImpactAt - startAt) / speed, function()
			if current() then
				ToolFX.SpinBit(tool)
				ToolAura.Flare(tool, "Hit")
			end
		end)
		-- the contact: at the marker (it comes with their hit-stop's timing), or ImpactAt plus a moment if none comes
		local done = false
		local function contact(byMarker: boolean)
			if done then
				return
			end
			done = true
			local now = os.clock()
			if now - (lastContact[character] or -math.huge) < 0.05 or not tool.Parent then
				return
			end
			lastContact[character] = now
			if otherContact then
				local tier = tool:GetAttribute("Tier")
				task.spawn(otherContact, character, tool, familyNameOf[family], if type(tier) == "number" then tier else 1,
					chopOf[variant] ~= nil, finisherOf[variant] ~= nil)
			end
			if contactProbe then
				task.delay(0.02, function()
					contactProbe:Fire(character.Name, variant, byMarker, track.Speed)
				end)
			end
		end
		local marker
		marker = track:GetMarkerReachedSignal("Contact"):Connect(function()
			marker:Disconnect()
			contact(true)
			if finisherOf[variant] then
				hitStop(animator, finisherOf[variant], tool)
			end
		end)
		task.delay(math.max(0, family.ImpactAt - startAt) / speed + 0.15, function()
			if marker.Connected then
				marker:Disconnect()
			end
			if track.IsPlaying or current() then -- (a swing cut off before its contact by the next: that one's contact)
				contact(false)
			end
		end)
	end)
end

-- Your new tool: the banner with the tool spinning, and a flash in your hand -------------------------------------

-- A ViewportFrame over the banner's title with a copy of the tool turning in it. Returns its clean-up.
local function spinningTool(frame: Frame, tool: Tool)
	local viewport = Instance.new("ViewportFrame")
	viewport.Name = "ToolSpin"
	viewport.BackgroundTransparency = 1
	viewport.AnchorPoint = Vector2.new(0.5, 1)
	viewport.Position = UDim2.new(0.5, 0, 0, 14)
	viewport.Size = UDim2.fromOffset(250, 250)
	viewport.Ambient = Color3.fromRGB(175, 180, 195)
	viewport.LightColor = WHITE
	viewport.LightDirection = Vector3.new(-1, -1.5, -1)
	viewport.Parent = frame
	local world = Instance.new("WorldModel")
	world.Parent = viewport
	local model = Instance.new("Model")
	for _, part in tool:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 1 then
			local copy = part:Clone()
			for _, child in copy:GetChildren() do
				if not child:IsA("SpecialMesh") and not child:IsA("SurfaceAppearance") then
					child:Destroy() -- (welds, trails, lights: the copy only needs to be seen)
				end
			end
			copy.Anchored = true
			copy.CFrame = part.CFrame
			copy.Parent = model
		end
	end
	model.Parent = world
	local box, size = model:GetBoundingBox()
	local centre = box.Position
	local base = {}
	for _, part in model:GetChildren() do
		base[part] = CFrame.new(-centre) * part.CFrame
	end
	-- the tool's own axes: the handle along the hand's grip; stand it up (its longest side upright) and turn it
	local handle = tool:FindFirstChild("Handle")
	local upright = if handle then (CFrame.new(handle.Position) * handle.CFrame.Rotation):Inverse() else CFrame.identity
	upright = upright - upright.Position
	local camera = Instance.new("Camera")
	camera.FieldOfView = 30
	local reach = math.max(size.X, size.Y, size.Z)
	camera.CFrame = CFrame.lookAt(Vector3.new(0, 0, reach * 2.1), Vector3.zero)
	camera.Parent = viewport
	viewport.CurrentCamera = camera
	local started = os.clock()
	local connection = RunService.RenderStepped:Connect(function()
		local turn = CFrame.Angles(math.rad(-12), (os.clock() - started) * 2.6, 0) * CFrame.Angles(0, 0, math.rad(-20))
		local parts, frames = {}, {}
		for part, offset in base do
			table.insert(parts, part)
			table.insert(frames, turn * upright * offset)
		end
		world:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end)
	return function()
		connection:Disconnect()
		viewport:Destroy()
	end
end

local function flash(tool: Tool, colour: Color3)
	local highlight = Instance.new("Highlight")
	highlight.Name = "NewToolFlash"
	highlight.Adornee = tool
	highlight.FillColor = WHITE
	highlight.OutlineColor = colour
	highlight.FillTransparency = 0.05
	highlight.OutlineTransparency = 0
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Parent = tool
	TweenService:Create(highlight, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { FillTransparency = 1, OutlineTransparency = 1 }):Play()
	Debris:AddItem(highlight, 0.8)
	local handle = tool:FindFirstChild("Handle")
	local tip = handle and (handle:FindFirstChild("Tip") or handle)
	if tip and not Effects.Reduced() then
		local sparkles = Instance.new("ParticleEmitter")
		sparkles.Texture = EffectsConfig.Texture("Sparkle")
		sparkles.Color = ColorSequence.new(WHITE, colour)
		sparkles.Rate = 0
		sparkles.Speed = NumberRange.new(4, 9)
		sparkles.SpreadAngle = Vector2.new(180, 180)
		sparkles.Size = NumberSequence.new(0.6, 0)
		sparkles.Lifetime = NumberRange.new(0.4, 0.7)
		sparkles.LightEmission = 1
		sparkles.Parent = tip
		sparkles:Emit(16)
		Debris:AddItem(sparkles, 1)
	end
end

-- (the daily calendar's exclusive-tool moment uses these too: DailyWindow.client)
ToolFX.SpinningTool = spinningTool
function ToolFX.Flash(tool: Tool, colour: Color3)
	flash(tool, colour)
	ToolAura.Flare(tool, "NewTool")
end

local lastTier: number? = nil
local function onOwnTool(tool: Tool)
	if tool:GetAttribute("Exclusive") then
		return -- (an exclusive tool taken off the shelf isn't a new tool: the daily calendar shows its own moment)
	end
	local tier = tierOf(tool)
	local previous = lastTier
	lastTier = tier
	if not previous or tier <= previous then
		return -- (joining, a respawn, a rebirth, a new skin: no new tool)
	end
	local info = UpgradeConfig.ToolLook(tier)
	local colour = IceLooks.ToolSparks[tier] or WHITE
	Banners.Big("New tool!", info and info.Name or "", colour, 2.8, function(frame)
		return spinningTool(frame, tool)
	end)
	flash(tool, colour)
	ToolAura.Flare(tool, "NewTool")
end

-- Every character: dress its tool when it's equipped; others' swings; your new tools.
local function watchCharacter(owner: Player, character: Model)
	local function onChild(child: Instance)
		if child.Name ~= ToolFX.ToolName or not child:IsA("Tool") then
			return
		end
		dress(child, owner == player)
		child:GetAttributeChangedSignal("Skin"):Connect(function()
			dress(child, owner == player)
		end)
		if owner == player then
			onOwnTool(child)
		end
	end
	for _, child in character:GetChildren() do
		task.spawn(onChild, child)
	end
	character.ChildAdded:Connect(onChild)
	if owner ~= player then
		task.spawn(watchSwings, character)
	end
end

local function watchPlayer(owner: Player)
	if owner.Character then
		task.spawn(watchCharacter, owner, owner.Character)
	end
	owner.CharacterAdded:Connect(function(character)
		watchCharacter(owner, character)
	end)
end

function ToolFX.Start()
	ToolAura.Start()
	if RunService:IsStudio() then
		-- (Studio: the performance tests' stand-in players, PetFollow's StudioCrowd: their tools dressed like others')
		local function standIn(child: Instance)
			if child:IsA("Model") and string.match(child.Name, "^StudioCrowd%d+$") and not workspace:GetAttribute("StudioNoToolAura") then
				local tool = child:WaitForChild(ToolFX.ToolName, 5)
				if tool then
					dress(tool, false)
					task.spawn(watchSwings, child)
				end
			end
		end
		workspace.ChildAdded:Connect(standIn)
		for _, child in workspace:GetChildren() do
			task.spawn(standIn, child)
		end
	end
	for _, owner in Players:GetPlayers() do
		watchPlayer(owner)
	end
	Players.PlayerAdded:Connect(watchPlayer)
	Players.PlayerRemoving:Connect(function(owner)
		if owner.Character then
			lastSwing[owner.Character] = nil
			lastContact[owner.Character] = nil
		end
	end)
	-- reduced effects on or off: every tool's light follows
	local reduced = Effects.Reduced()
	ClientState.Changed(function()
		if Effects.Reduced() ~= reduced then
			reduced = Effects.Reduced()
			for _, owner in Players:GetPlayers() do
				local tool = owner.Character and owner.Character:FindFirstChild(ToolFX.ToolName)
				if tool then
					dress(tool, owner == player)
				end
			end
		end
	end)
end

return ToolFX
