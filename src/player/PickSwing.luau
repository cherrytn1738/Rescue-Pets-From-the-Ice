--[[
PickSwing (client): the swing of the tool you hold (SwingConfig: its family's variants take turns, Pick, Hammer, Axe,
Sword or Spear). Played with the local character's Animator, so every player sees it (a character's animations
replicate from its owner). The plan is store-assets/visual-review/swings/SWING_SPEC.md.
 * Contact first (section 3): a click starts a swing and nothing else. Everything the hit shows (the chips, the sound,
   the damage number, the block's squash, the camera nudge) and the counted tap come at the swing's contact:
   PickSwing.Click(onContact, onStart) calls onContact there with { Tool, Tip } (the tool's Tip attachment's position
   then); onStart(secondsToContact), if given, as the swing starts (SwingReach turns you to face the ice).
   Today's animations: the contact is the family's ImpactAt. PickSwing.ContactDelay() is a fresh swing's time to its
   contact (a dash is timed so the contact comes as it ends); PickSwing.ClearBuffer() drops the clicks waiting (a
   cancelled dash).
 * One click, one swing, one contact (section 7): a click while a swing hasn't reached its cancel window (its contact,
   the hit-stop, then SwingConfig.Rhythm.CancelAfter) waits in the buffer (SwingRules.Buffer: at most BufferSize, none
   older than BufferMaxAge; a click with the buffer full is dropped, no swing and no tap) and starts there, blending in
   from the follow-through (FollowBlend). Nothing cuts a swing before its contact.
 * The click rate (SwingRules.Rhythm, an average of the gaps): from HurryFrom taps a second a swing plays quicker, so it
   reaches its cancel window as the next click comes (SwingRules.SwingSpeed, at most MaxSpeed); from Fast.EnterRate the
   fast chops take over (the family's FastLeft and FastRight in turn, 100 ms each, upper body only, each from where the
   last ended; SwingRules.ChopSpeed; every third the accent: a longer stop, louder), back to single swings below
   Fast.LeaveRate; the last chop of a run eases back to the hold.
 * The legs and pelvis (the variant's <Variant>Stance: the pelvis turning into the swing, the knees dropping into the
   hit, the feet planted) only while the character is (nearly) standing still, so walking legs stay free.
 * The hold: while the tool is held, its family's <Family>Hold loops (the right arm only, Movement priority: over the
   default tool hold, under the swings), so every swing starts and ends exactly where the arm already is.
 * The uploads (SwingConfig.AnimationIds): each animation's new upload, unless ContentProvider's preload says it failed
   to load (still in moderation, or refused): then its old upload (AnimationIds.Old: the 24 variants' old poses), or
   none (see below). A failure heard after the tracks were made rebuilds them, so a swing never plays blank.
 * Studio: with SwingConfig.StudioBuildsPoses (off) every animation is built from SwingConfig's poses and registered
   (SwingAnimations.Register, your screen only) in place of the uploads: for poses changed since the last upload.
 * At the contact: the hit-stop (section 5: the swing and its stance freeze on the contact pose for the family's
   HitStop, longer by tier: SwingRules.Curve; the next click waiting starts once it's over), the camera nudge along the
   variant's strike direction with a roll kick (Effects.Nudge: none with reduced effects) and a drill's bit spinning
   (ToolFX.SpinBit). onContact's hit carries HitStop (seconds), so the block holds its squash and the chips launch as
   the stop ends (TapFeedback).
 * At the strike's start (the wind-up's end): the whoosh (SwingSounds.Whoosh).
 * Every tool draws its smear from the strike's start to just after the contact (ToolFX.Smear).
 * The bigger tools swing heavier (section 8): the tier's weight w (SwingRules.Curve) blends the variant's Heavy pose set
   in (the variant at 1 - w, "<Variant>Heavy" at w, their stances too), plays slower (x 1 + 0.55 w), stops longer and
   kicks the camera harder; the chips grow in TapFeedback, the smear in ToolFX.
 * The finisher (section 10): a click whose `final` check (PickSwing.Click's third argument: TapFeedback.FinalNext)
   says its contact will break the block plays the family's Finisher (SwingConfig.Finisher: a bigger wind-up, a hang,
   a later contact) in place of the next variant, even in fast chop, at its own speed (no hurry), with its stance; at
   contact the longer hit-stop (SwingRules.FinisherTiming), the nudge x Finisher.Nudge, the FOV punch (Effects.FovPunch)
   and hit.Finisher = true; its own whoosh (SwingSounds.FinisherWhoosh) at the strike's start.
 * Swords and the magical tools draw a trail during the slash (ToolFX.Trail: the tool's SwingTrail, in the tier's
   spark colour; not with reduced effects). Other players see both through ToolFX too.
 * An R6 avatar, or a variant with no animation that loads, gets the default tool slash instead (its contact
   SwingConfig.DefaultSlashContact after the click); a missing Heavy set plays the Light one, missing fast chops play
   single swings, a missing finisher the next variant, a missing stance or hold nothing.
 * Studio only, for the Swing Lab (SwingLab.client): PickSwing.SetAnimations({ [name] = temporary id }) plays those
   animations in place of the uploaded ones (poses being tuned: SwingAnimations.Register); PickSwing.SetTimeScale(k)
   plays everything k times as fast (0.25: slow motion: the swing, its contact, the nudge and the trail);
   PickSwing.ForceVariant(name?) plays only that variant (blended with its Heavy set by the tier; nil: they take turns).
]]
local ContentProvider = game:GetService("ContentProvider")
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
local current = nil -- the swing in progress: { onContact, tool, family?, contacted, free (its hit-stop is over) }
-- (a click: { contact = onContact, start = onStart? })
local buffer = SwingRules.Buffer(SwingConfig.Rhythm)
-- the Swing Lab's (Studio only)
local overrides = {} -- [animation name] = temporary id
local timeScale = 1
local forcedVariant: string? = nil
local holdTrack: AnimationTrack? = nil

-- Studio: every animation built from SwingConfig's poses, registered once (SwingConfig.StudioBuildsPoses).
local function studioBuilds()
	return SwingAnimations.StudioBuilt()
end

-- What the preload heard back for each uploaded animation: [asset number] = Enum.AssetFetchStatus.
local fetched = {}
local function failed(id: number?): boolean
	local status = id and fetched[tostring(id)]
	return status == Enum.AssetFetchStatus.Failure or status == Enum.AssetFetchStatus.TimedOut
end
-- An animation's upload to play: its new one, else its old one, unless the preload heard it failed (nil: none).
local function uploadedId(name: string): number?
	for _, id in { SwingConfig.AnimationIds.R15[name], SwingConfig.AnimationIds.Old[name] } do
		if id and id > 0 and not failed(id) then
			return id
		end
	end
	return nil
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
	for name in SwingConfig.AnimationIds.R15 do
		local id = uploadedId(name)
		if id then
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
local RHYTHM = SwingConfig.Rhythm
local rhythm = SwingRules.Rhythm(RHYTHM)

-- The swing's cancel window opens: the next click waiting, if any, starts (blending in from the follow-through).
local function cancelWindow(swing)
	if swing.free then
		return
	end
	swing.free = true
	local clickedAt, click = buffer:Take(os.clock())
	if clickedAt then
		start(click)
	end
end

-- (a timer for `due` (os.clock()): every step of a swing is timed from where it should have been, never from when the
-- last timer fired, so a frame's lateness never adds up over a run of swings)
local function at(due: number, callback, ...)
	local wait = due - os.clock()
	if wait <= 0 then
		callback(...)
	else
		task.delay(wait, callback, ...)
	end
end

-- The hit-stop is over: the swing (and its stance) play on; its cancel window opens CancelAfter later.
local function release(swing)
	if current == swing then
		for _, track in swing.tracks do
			if track.IsPlaying then
				track:AdjustSpeed(swing.speed)
			end
		end
	end
	at(swing.contactDue + swing.hitStop + RHYTHM.CancelAfter / timeScale, cancelWindow, swing)
end

-- The swing reaches its contact: the hit-stop freezes it on the contact pose, the hit lands (onContact) and the camera
-- kicks; the next click waiting starts at the cancel window (the stop, then CancelAfter).
local function contact(swing)
	if swing.contacted then
		return
	end
	swing.contacted = true
	local tool = swing.tool
	local hitStop = 0
	if swing.family and tool and tool.Parent then
		hitStop = swing.hitStop
		for _, track in swing.tracks do
			if track.IsPlaying then
				track.TimePosition = swing.contactAt -- (exactly on the contact pose: the delay lands a frame late)
				track:AdjustSpeed(0)
			end
		end
		local nudge = swing.family.Nudge
		local share = swing.nudge * (if swing.chop then RHYTHM.Fast.Nudge else 1)
		Effects.Nudge(nudge.Strength * share, nudge.Seconds / timeScale, swing.direction, (nudge.Roll or 0) * share * swing.rollSign)
		if swing.finisher then
			local fov = SwingConfig.Finisher.Fov
			Effects.FovPunch(fov.Degrees, fov.Seconds / timeScale)
		end
		ToolFX.SpinBit(tool)
	end
	local tip = tool and tool.Parent and tool:FindFirstChild("Tip", true)
	local ok, err = pcall(swing.onContact, {
		Tool = tool,
		Tip = if tip and tip:IsA("Attachment") then tip.WorldPosition else nil,
		HitStop = hitStop,
		Chop = swing.chop,
		Accent = swing.accent,
		Family = swing.familyName,
		Tier = swing.tier,
		Rate = swing.rate,
		Finisher = swing.finisher,
	})
	if not ok then
		warn("[Swing] " .. tostring(err))
	end
	swing.contactDue = swing.contactDue or os.clock()
	at(swing.contactDue + hitStop, release, swing)
end

-- The strike's direction for the camera's kick (camera space) and the roll's side: a sideways strike rolls with it, an
-- overhead one alternates.
local rollSide = 1
local function strikeOf(family, key: string): (Vector3, number)
	local base = string.gsub(key, "Heavy$", "")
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
	local swing = { onContact = onContact, contacted = false, free = false, hitStop = 0, speed = 1, tracks = {}, nudge = 1 }
	local previous = current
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
	local familyKey = tool:GetAttribute("Family") or "Pick"
	-- (the tier's weight: its Heavy pose set blended in, slower, longer stops; an exclusive tool's look tier, 19 or 20,
	-- weighs a little more than tier 18)
	local tier = tool:GetAttribute("Tier") or 1
	local family, blend = SwingConfig.Swing(familyKey, tier)
	local base = family
	local curve = SwingRules.Curve(tier)
	swing.nudge = curve.Nudge
	local now = os.clock()
	local waited = math.max(0, now - (click.at or now)) * timeScale
	local gap = rhythm:Gap()
	swing.familyName, swing.tier, swing.rate = familyKey, tier, if gap then 1 / math.max(gap, 1e-3) else nil
	local following = previous ~= nil and previous.track ~= nil and previous.track.IsPlaying
	local variant, track, stanceName, fade
	local plays = {} -- { track, weight } (a single swing: the variant and its Heavy set, blended by the tier's weight)
	local stanceNames = {}
	local timeline -- { WindUpEnd, ImpactAt, Length } of what plays
	local speed
	local chopping = click.mode == "Fast" and tracks ~= nil and tracks[base.Fast.Left] ~= nil and tracks[base.Fast.Right] ~= nil
	local finishing = false
	if click.final and tracks and family.Finisher and tracks[family.Finisher.Name] then
		local ok, result = pcall(click.final)
		finishing = ok and result == true
	end
	if finishing then
		-- the finisher: its own animation and stance, at its own speed (by the tier), the longer stop and bigger nudge
		local finisher = family.Finisher
		variant = finisher.Name
		track = tracks[variant]
		plays = { { track, 1 } }
		timeline = finisher
		local timing = SwingRules.FinisherTiming(familyKey, tier)
		swing.finisher = true
		swing.hitStop = timing.HitStop / timeScale
		swing.nudge = timing.Nudge
		speed = timeScale / curve.Playback
		swing.direction, swing.rollSign = strikeOf(family, finisher.Variant)
		stanceNames = { [finisher.Stance] = 1 }
		fade = (if following then RHYTHM.FollowBlend else SwingConfig.FadeIn) / timeScale
	elseif chopping then
		-- the fast chops: Left and Right in turn, each from where the last one ended; every third the accent
		local side, accent = rhythm:Chop()
		variant = base.Fast[side]
		track = tracks[variant]
		plays = { { track, 1 } }
		timeline = base.Fast
		swing.chop, swing.accent = true, accent
		local stop = if accent then RHYTHM.Fast.AccentStop else RHYTHM.Fast.HitStop
		swing.hitStop = stop / timeScale
		speed = SwingRules.ChopSpeed(SwingRules.Weight(tier), stop, gap, waited, RHYTHM) * timeScale
		swing.direction, swing.rollSign = strikeOf(base, "Fast" .. side)
		fade = RHYTHM.FollowBlend / timeScale
	else
		local familyName = familyKey
		local sameFamily = lastFamily == familyName
		variant = SwingConfig.NextVariant(family, if sameFamily then lastVariant else nil)
		if forcedVariant and table.find(family.Variants, forcedVariant) then
			variant = forcedVariant
		end
		track = tracks and tracks[variant]
		if not track then
			defaultSlash(tool)
			began(click, SwingConfig.DefaultSlashContact)
			task.delay(SwingConfig.DefaultSlashContact, contact, swing)
			return
		end
		lastVariant, lastFamily = variant, familyName
		timeline = family
		local stop = family.HitStop * curve.HitStop
		swing.hitStop = stop / timeScale
		speed = SwingRules.SwingSpeed(family.ImpactAt, stop, 1 / curve.Playback, gap, waited, RHYTHM) * timeScale
		swing.direction, swing.rollSign = strikeOf(family, variant)
		stanceName = SwingConfig.StanceOf(variant)
		fade = (if following then RHYTHM.FollowBlend else SwingConfig.FadeIn) / timeScale
		local heavyTrack = tracks[variant .. "Heavy"]
		if heavyTrack and blend >= 1 then
			plays = { { heavyTrack, 1 } }
		elseif heavyTrack and blend > 0 then
			plays = { { track, 1 - blend }, { heavyTrack, blend } }
		else
			plays = { { track, 1 } }
		end
		stanceNames = { [stanceName] = 1 - blend, [variant .. "HeavyStance"] = blend }
		if not tracks[variant .. "HeavyStance"] then
			stanceNames = { [stanceName] = 1 }
		end
	end
	swing.family = family
	swing.contactAt = timeline.ImpactAt
	local root = character:FindFirstChild("HumanoidRootPart")
	local standing = root and (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude < SwingConfig.StanceWhenSlowerThan
	if standing then
		for name, weight in stanceNames do
			if weight > 0 and tracks[name] then
				table.insert(plays, { tracks[name], weight })
			end
		end
	end
	local playing = {}
	for _, play in plays do
		playing[play[1]] = true
	end
	for name, other in tracks do
		if not playing[other] and other.IsPlaying and not SwingConfig.IsHold(name) then
			other:Stop(fade)
		end
	end
	for _, play in plays do
		play[1]:Play(fade, play[2], speed)
		play[1].TimePosition = 0
		table.insert(swing.tracks, play[1])
	end
	swing.track, swing.speed = track, speed
	local function isCurrent()
		return current == swing -- (not when the next swing already followed it)
	end
	local trailOf = { WindUpEnd = timeline.WindUpEnd, ImpactAt = timeline.ImpactAt, Trail = family.Trail }
	if ToolFX.HasTrail(tool, trailOf) then
		ToolFX.Trail(tool, trailOf, 0, speed, isCurrent)
	end
	ToolFX.Smear(tool, trailOf, 0, speed, isCurrent)
	task.delay(timeline.WindUpEnd / speed, function()
		if isCurrent() then
			if not (swing.finisher and SwingSounds.FinisherWhoosh(tier)) then
				SwingSounds.Whoosh(familyKey, tier, swing.chop, swing.rate)
			end
		end
	end)
	if swing.chop then
		-- the last chop of a run ends on its ready pose: held there, then eased back to the hold
		task.delay(timeline.Length / speed + swing.hitStop - 0.005, function()
			if isCurrent() and track.IsPlaying then
				track:AdjustSpeed(0)
				track:Stop(RHYTHM.Fast.ReturnSeconds / timeScale)
			end
		end)
	end
	local toContact = timeline.ImpactAt / speed
	swing.contactDue = now + toContact
	began(click, toContact)
	at(swing.contactDue, contact, swing)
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

-- Every upload (new and old) preloaded once; one that fails to load is left out from then on (uploadedId), and the
-- tracks made before the preload heard back are made again without it.
task.spawn(function()
	local animations = {}
	for _, list in { SwingConfig.AnimationIds.R15, SwingConfig.AnimationIds.Old } do
		for _, id in list do
			if id > 0 then
				local animation = Instance.new("Animation")
				animation.AnimationId = "rbxassetid://" .. id
				table.insert(animations, animation)
			end
		end
	end
	pcall(ContentProvider.PreloadAsync, ContentProvider, animations, function(contentId: string, status: Enum.AssetFetchStatus)
		fetched[string.match(contentId, "%d+") or contentId] = status
	end)
	local any = false
	for name, id in SwingConfig.AnimationIds.R15 do
		if failed(id) then
			any = true
			warn(`[Swing] the {name} animation didn't load (in moderation?): {if uploadedId(name) then "its old upload" else "left out"} meanwhile`)
		end
	end
	if any then
		loaded = nil -- (the tracks are made again, without the ones that failed)
		refreshHold()
	end
end)

-- A click: swing now, or wait for the swing in progress to reach its contact. onContact(hit) runs at this click's
-- contact. final(), if given, is asked as the swing starts: true plays the finisher. options.Auto: Auto Pick's swing
-- (section 11): it leaves the click rate (and the fast chops) and PickSwing.LastHandClick alone. Returns false when the
-- click is dropped (the buffer is full: no swing, no tap).
local lastHandClick = -math.huge
function PickSwing.Click(onContact: ({ Tool: Tool?, Tip: Vector3? }) -> (), onStart: ((number) -> ())?, final: (() -> boolean)?, options: { Auto: boolean? }?): boolean
	local now = os.clock()
	local auto = options ~= nil and options.Auto == true
	if not auto then
		lastHandClick = now
	end
	local click = { contact = onContact, start = onStart, final = final, at = now, mode = if auto then "Single" else rhythm:Click(now) }
	if current and not current.free then
		return buffer:Push(now, click) -- (before its cancel window: its contact, its hit-stop, then CancelAfter)
	end
	start(click)
	return true
end

-- os.clock() of your last click (not Auto Pick's swings): you're swinging by hand.
function PickSwing.LastHandClick(): number
	return lastHandClick
end

-- Whether you're in the fast chops now (the click rate past Fast.EnterRate, and clicking: no pause past ResetGap): the
-- speed lines (Juice).
function PickSwing.Chopping(): boolean
	return rhythm.mode == "Fast" and rhythm.last ~= nil and os.clock() - rhythm.last < RHYTHM.ResetGap
end

-- A fresh swing's time from its start to its contact, for the tool in your hand.
function PickSwing.ContactDelay(): number
	local character = player.Character
	local tool = character and character:FindFirstChild(PickSwing.ToolName)
	if not tool or not tool:IsA("Tool") then
		return 0
	end
	local tracks = tracksFor(character)
	local tier = tool:GetAttribute("Tier")
	local family = SwingConfig.Swing(tool:GetAttribute("Family"), tier)
	if not tracks or not next(tracks) then
		return SwingConfig.DefaultSlashContact
	end
	return family.ImpactAt * SwingRules.Curve(tier).Playback / timeScale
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
