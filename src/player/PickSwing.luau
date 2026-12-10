--[[
PickSwing (client): the swing of the tool you hold (SwingConfig: its family's variants take turns, Pick, Hammer, Axe,
Sword or Spear). Played with the local character's Animator, so every player sees it (a character's animations
replicate from its owner). The plan is store-assets/visual-review/swings/SWING_SPEC.md.
 * Contact first (section 3): a click starts a swing and nothing else. Everything the hit shows (the chips, the sound,
   the "+N", the block's squash, the camera nudge) and the counted tap come at the swing's contact:
   PickSwing.Click(onContact, onStart) calls onContact there with { Tool, Tip } (the tool's Tip attachment's position
   then); onStart(secondsToContact), if given, as the swing starts (SwingReach turns you to face the ice).
   Today's animations: the contact is the family's ImpactAt. PickSwing.ContactDelay() is a fresh swing's time to its
   contact (a dash is timed so the contact comes as it ends); PickSwing.ClearBuffer() drops the clicks waiting (a
   cancelled dash).
 * One click, one swing, one contact: a click while a swing hasn't reached its contact waits in the buffer
   (SwingRules.Buffer: at most SwingConfig.Rhythm.BufferSize, none older than BufferMaxAge; a click with the buffer full
   is dropped, no swing and no tap) and starts at that contact. Nothing cuts a swing before its contact. A swing that
   follows another quickly plays faster (SwingConfig.SpeedFor, up to the family's MaxSpeed) and starts part way into
   its wind-up, so its strike comes sooner.
 * The legs and pelvis (the variant's <Variant>Stance: the pelvis turning into the swing, the knees dropping into the
   hit, the feet planted) only while the character is (nearly) standing still, so walking legs stay free.
 * The hold: while the tool is held, its family's <Family>Hold loops (the right arm only, Movement priority: over the
   default tool hold, under the swings), so every swing starts and ends exactly where the arm already is.
 * Studio: with SwingConfig.StudioBuildsPoses every animation is built from SwingConfig's poses and registered
   (SwingAnimations.Register, your screen only) in place of the uploads, which are the old poses until uploaded again.
 * At the contact: the hit-stop (section 5: the swing and its stance freeze on the contact pose for the family's
   HitStop, longer by tier: SwingRules.Curve; the next click waiting starts once it's over), the camera nudge along the
   variant's strike direction with a roll kick (Effects.Nudge: none with reduced effects) and a drill's bit spinning
   (ToolFX.SpinBit). onContact's hit carries HitStop (seconds), so the block holds its squash and the chips launch as
   the stop ends (TapFeedback).
 * At the strike's start (the wind-up's end): the whoosh (SwingSounds.Whoosh).
 * Every tool draws its smear from the strike's start to just after the contact (ToolFX.Smear).
 * The bigger tools swing heavier (SwingConfig.Swing: tiers 11-13 a stronger nudge, 14-18 the family's Heavy swing).
 * Swords and the magical tools draw a trail during the slash (ToolFX.Trail: the tool's SwingTrail, in the tier's
   spark colour; not with reduced effects). Other players see both through ToolFX too.
 * An R6 avatar, or a variant with no uploaded animation, gets the default tool slash instead (its contact
   SwingConfig.DefaultSlashContact after the click).
 * Studio only, for the Swing Lab (SwingLab.client): PickSwing.SetAnimations({ [name] = temporary id }) plays those
   animations in place of the uploaded ones (poses being tuned: SwingAnimations.Register); PickSwing.SetTimeScale(k)
   plays everything k times as fast (0.25: slow motion: the swing, its contact, the nudge and the trail);
   PickSwing.ForceVariant(name?) plays only that variant (its Heavy version on a heavy swing; nil: they take turns).
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local SwingAnimations = require(ReplicatedStorage.SwingAnimations)
local SwingConfig = require(ReplicatedStorage.SwingConfig)
local SwingRules = require(ReplicatedStorage.SwingRules)
local Effects = require(script.Parent.Effects)
local SwingSounds = require(script.Parent.SwingSounds)
local ToolFX = require(script.Parent.ToolFX)

local PickSwing = {}

PickSwing.ToolName = "IceTool" -- (PickService's name for the held tool)

local player = Players.LocalPlayer
local loaded = nil -- { character, tracks = { [name] = AnimationTrack } }
local lastVariant: string? = nil
local lastFamily: string? = nil
local lastStart: number? = nil
local current = nil -- the swing in progress: { onContact, tool, family?, contacted, free (its hit-stop is over) }
-- (a click: { contact = onContact, start = onStart? })
local buffer = SwingRules.Buffer(SwingConfig.Rhythm)
-- the Swing Lab's (Studio only)
local overrides = {} -- [animation name] = temporary id
local timeScale = 1
local forcedVariant: string? = nil
local studioBuilt = nil -- (Studio, StudioBuildsPoses) [animation name] = the temporary id of its build
local holdTrack: AnimationTrack? = nil

-- Studio: every animation built from SwingConfig's poses, registered once (SwingConfig.StudioBuildsPoses).
local function studioBuilds()
	if studioBuilt or not (RunService:IsStudio() and SwingConfig.StudioBuildsPoses) then
		return studioBuilt or {}
	end
	studioBuilt = {}
	for name, frames in SwingConfig.R15 do
		studioBuilt[name] = SwingAnimations.Register(name, frames)
	end
	return studioBuilt
end

local function tracksFor(character: Model)
	if loaded and loaded.character == character then
		return loaded.tracks
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	if not animator or humanoid.RigType ~= Enum.HumanoidRigType.R15 then
		return nil
	end
	local ids = {}
	for name, id in SwingConfig.AnimationIds.R15 do
		if id > 0 then
			ids[name] = "rbxassetid://" .. id
		end
	end
	for name, id in studioBuilds() do
		ids[name] = id
	end
	for name, id in overrides do
		ids[name] = id
	end
	local tracks = {}
	for name, id in ids do
		local animation = Instance.new("Animation")
		animation.Name = name -- (the recorder and the review tools read it)
		animation.AnimationId = id
		local ok, track = pcall(animator.LoadAnimation, animator, animation)
		if ok and track then
			local hold = SwingConfig.IsHold(name)
			track.Priority = if hold then Enum.AnimationPriority.Movement else Enum.AnimationPriority.Action
			track.Looped = hold
			tracks[name] = track
		end
	end
	loaded = { character = character, tracks = tracks }
	return tracks
end

-- The old swing: the default Animate script's tool slash.
local function defaultSlash(tool: Tool)
	if not tool:FindFirstChild("toolanim") then
		local anim = Instance.new("StringValue")
		anim.Name = "toolanim"
		anim.Value = "Slash"
		anim.Parent = tool
	end
end

local start

-- The hit-stop is over: the swing (and its stance) play on, and the next click waiting, if any, starts.
local function release(swing)
	if swing.free then
		return
	end
	swing.free = true
	if current == swing then
		for _, track in { swing.track, swing.stance } do
			if track and track.IsPlaying then
				track:AdjustSpeed(swing.speed)
			end
		end
	end
	local clickedAt, click = buffer:Take(os.clock())
	if clickedAt then
		start(click)
	end
end

-- The swing reaches its contact: the hit-stop freezes it on the contact pose, the hit lands (onContact) and the camera
-- kicks; the next click waiting starts once the stop is over.
local function contact(swing)
	if swing.contacted then
		return
	end
	swing.contacted = true
	local tool = swing.tool
	local hitStop = 0
	if swing.family and tool and tool.Parent then
		hitStop = swing.hitStop
		for _, track in { swing.track, swing.stance } do
			if track and track.IsPlaying then
				track.TimePosition = swing.family.ImpactAt -- (exactly on the contact pose: the delay lands a frame late)
				track:AdjustSpeed(0)
			end
		end
		local nudge = swing.family.Nudge
		Effects.Nudge(nudge.Strength, nudge.Seconds / timeScale, swing.direction, (nudge.Roll or 0) * swing.rollSign)
		ToolFX.SpinBit(tool)
	end
	local tip = tool and tool.Parent and tool:FindFirstChild("Tip", true)
	local ok, err = pcall(swing.onContact, {
		Tool = tool,
		Tip = if tip and tip:IsA("Attachment") then tip.WorldPosition else nil,
		HitStop = hitStop,
	})
	if not ok then
		warn("[Swing] " .. tostring(err))
	end
	if hitStop > 0 then
		task.delay(hitStop, release, swing)
	else
		release(swing)
	end
end

-- The strike's direction for the camera's kick (camera space) and the roll's side: a sideways strike rolls with it, an
-- overhead one alternates.
local rollSide = 1
local function strikeOf(family, variant: string): (Vector3, number)
	local base = string.gsub(variant, "Heavy$", "")
	local d = family.Strikes and family.Strikes[base]
	local direction = if d then Vector3.new(d[1], d[2], d[3]).Unit else Vector3.new(0, -1, 0.5).Unit
	rollSide = -rollSide
	local side = if math.abs(direction.X) > 0.05 then -math.sign(direction.X) else rollSide
	return direction, side
end

local function began(click, seconds: number)
	if click.start then
		local ok, err = pcall(click.start, seconds)
		if not ok then
			warn("[Swing] " .. tostring(err))
		end
	end
end

function start(click)
	local onContact = click.contact
	local swing = { onContact = onContact, contacted = false, free = false, hitStop = 0, speed = 1 }
	current = swing
	local character = player.Character
	local tool = character and character:FindFirstChild(PickSwing.ToolName)
	if not tool or not tool:IsA("Tool") then
		began(click, 0)
		task.defer(contact, swing) -- (nothing to swing: the hit lands at once)
		return
	end
	swing.tool = tool
	local tracks = tracksFor(character)
	-- (tiers 14-18: the heavy swing; an exclusive tool borrows a tier's swing: SwingTier)
	local family = SwingConfig.Swing(tool:GetAttribute("Family"), tool:GetAttribute("SwingTier") or tool:GetAttribute("Tier"))
	if tracks and not tracks[family.Variants[1]] then
		family = SwingConfig.Family(tool:GetAttribute("Family")) -- (a heavy swing not uploaded yet: the family's own)
	end
	local familyName = (tool:GetAttribute("Family") or "Pick") .. family.Weight
	local now = os.clock()
	local sameFamily = lastFamily == familyName
	local variant = SwingConfig.NextVariant(family, if sameFamily then lastVariant else nil)
	local track = tracks and tracks[variant]
	if forcedVariant then
		local wanted = if family.Weight == "Heavy" then forcedVariant .. "Heavy" else forcedVariant
		if table.find(family.Variants, wanted) and tracks and tracks[wanted] then
			variant, track = wanted, tracks[wanted]
		end
	end
	if not track then
		defaultSlash(tool)
		began(click, SwingConfig.DefaultSlashContact)
		task.delay(SwingConfig.DefaultSlashContact, contact, swing)
		return
	end
	swing.family = family
	local tier = tool:GetAttribute("SwingTier") or tool:GetAttribute("Tier") or 1
	swing.hitStop = family.HitStop * SwingRules.Curve(tier).HitStop / timeScale
	swing.direction, swing.rollSign = strikeOf(family, variant)
	local since = if lastStart and sameFamily then (now - lastStart) * timeScale else nil
	local speed = SwingConfig.SpeedFor(family, since) * timeScale
	-- following a swing still going: start at the middle of the wind-up, so the strike comes sooner
	local startAt = if since and since < family.Length then family.WindUpEnd * 0.5 else 0
	local fade = SwingConfig.FadeIn / timeScale
	local root = character:FindFirstChild("HumanoidRootPart")
	local standing = root and (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude < SwingConfig.StanceWhenSlowerThan
	local stanceName = SwingConfig.StanceOf(variant)
	local stance = if standing then tracks[stanceName] else nil
	for name, other in tracks do
		if name ~= variant and name ~= stanceName and other.IsPlaying and not SwingConfig.IsHold(name) then
			other:Stop(fade)
		end
	end
	track:Play(fade, 1, speed)
	track.TimePosition = startAt
	if stance then
		stance:Play(fade, 1, speed)
		stance.TimePosition = startAt
	elseif tracks[stanceName] and tracks[stanceName].IsPlaying then
		tracks[stanceName]:Stop(fade)
	end
	swing.track, swing.stance, swing.speed = track, stance, speed
	lastVariant, lastFamily, lastStart = variant, familyName, now
	local function isCurrent()
		return current == swing -- (not when the next swing already followed it)
	end
	if ToolFX.HasTrail(tool, family) then
		ToolFX.Trail(tool, family, startAt, speed, isCurrent)
	end
	ToolFX.Smear(tool, family, startAt, speed, isCurrent)
	local toStrike = math.max(0, family.WindUpEnd - startAt) / speed
	task.delay(toStrike, function()
		if isCurrent() then
			SwingSounds.Whoosh(tool:GetAttribute("Family"), tier)
		end
	end)
	local toContact = math.max(0, family.ImpactAt - startAt) / speed
	began(click, toContact)
	task.delay(toContact, contact, swing)
end

-- The hold: the held tool's family's hold loops (its right arm), or none without a tool.
local function refreshHold()
	local character = player.Character
	local tool = character and character:FindFirstChild(PickSwing.ToolName)
	local wanted: AnimationTrack? = nil
	if tool and tool:IsA("Tool") then
		local tracks = tracksFor(character)
		local family = SwingConfig.Family(tool:GetAttribute("Family"))
		wanted = tracks and tracks[family.Hold] or nil
	end
	if holdTrack == wanted then
		return
	end
	if holdTrack then
		holdTrack:Stop(SwingConfig.HoldFade)
	end
	holdTrack = wanted
	if wanted then
		wanted:Play(SwingConfig.HoldFade)
	end
end

local function watchCharacter(character: Model)
	local function changed(child: Instance)
		if child.Name == PickSwing.ToolName then
			task.defer(refreshHold)
			if child:IsA("Tool") and child.Parent == character then
				child:GetAttributeChangedSignal("Family"):Connect(function()
					task.defer(refreshHold)
				end)
			end
		end
	end
	character.ChildAdded:Connect(changed)
	character.ChildRemoved:Connect(changed)
	task.defer(refreshHold)
end
player.CharacterAdded:Connect(watchCharacter)
if player.Character then
	watchCharacter(player.Character)
end

-- A click: swing now, or wait for the swing in progress to reach its contact. onContact(hit) runs at this click's
-- contact. Returns false when the click is dropped (the buffer is full: no swing, no tap).
function PickSwing.Click(onContact: ({ Tool: Tool?, Tip: Vector3? }) -> (), onStart: ((number) -> ())?): boolean
	local click = { contact = onContact, start = onStart }
	if current and not current.free then
		return buffer:Push(os.clock(), click) -- (before its contact, or in its hit-stop)
	end
	start(click)
	return true
end

-- A fresh swing's time from its start to its contact, for the tool in your hand.
function PickSwing.ContactDelay(): number
	local character = player.Character
	local tool = character and character:FindFirstChild(PickSwing.ToolName)
	if not tool or not tool:IsA("Tool") then
		return 0
	end
	local tracks = tracksFor(character)
	local family = SwingConfig.Swing(tool:GetAttribute("Family"), tool:GetAttribute("SwingTier") or tool:GetAttribute("Tier"))
	if tracks and not tracks[family.Variants[1]] then
		family = SwingConfig.Family(tool:GetAttribute("Family"))
	end
	if not tracks or not next(tracks) then
		return SwingConfig.DefaultSlashContact
	end
	return family.ImpactAt / timeScale
end

-- Drops the clicks waiting for the swing in progress (a cancelled dash).
function PickSwing.ClearBuffer()
	buffer:Clear()
end

-- The Swing Lab's (Studio only; see the header).
function PickSwing.SetAnimations(map)
	if not RunService:IsStudio() then
		return
	end
	overrides = map or {}
	if loaded then
		for _, track in loaded.tracks do
			track:Stop(0)
		end
	end
	loaded = nil -- (loaded again with these at the next swing)
	holdTrack = nil
	task.defer(refreshHold)
end
function PickSwing.SetTimeScale(k: number)
	if RunService:IsStudio() and type(k) == "number" and k > 0 then
		timeScale = k
	end
end
function PickSwing.ForceVariant(name: string?)
	if RunService:IsStudio() then
		forcedVariant = name
	end
end

-- The variant last played (the visual review's swing shots).
function PickSwing.LastVariant(): string?
	return lastVariant
end

return PickSwing
