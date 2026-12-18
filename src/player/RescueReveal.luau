--[[
RescueReveal (client): your own rescue's roulette reveal (docs/GAME_DESIGN.md, "The rescue moment"; numbers in
RouletteConfig, rules RouletteRules, drawing RouletteView, sounds AudioConfig.Roulette).

 - The full version (RouletteRules.IsFull: a creature or variant new to you, a result of 1 in 100 or rarer, or 20 s
   since the last full one): letterbox bars, the camera eases in, the HUD hides, the music ducks; the broken block
   trembles and cracks (the build-up, shorter for common results); it bursts and the next block comes straight in
   behind the overlay; a silhouette pops up with "1 in X"; the roulette steps through real candidates (a key press each,
   slowing, the landing press on the real result); the luck ladder's climb (RouletteRules.Climb): a ladder of all seven
   rungs slides in at the side and the result climbs it from "Lucky!" one rung at a time to its own rung, each jump a
   whoosh-up riser, a landing hit and the rung's sting a step up C major (one file a jump, started Climb.Lead before it
   lands: AudioConfig.Roulette.Climb), the rung lighting with a pop and its word slammed in at the centre; rays, confetti,
   flash and burst as the climb reaches their rungs; the reveal (its colours and variant look, the name, the final
   "1 in X", a clover when luck helped); the bars leave and the camera goes back exactly where it was.
 - The quick version (everything else, and always with reduced effects): the silhouette pops, fills in, "1 in X", one
   landing press; under a second, no bars, no camera, no roulette. The block shatters at once. With reduced effects, a
   result that would have climbed shows its final rung's word under the card with its sting (RouletteRules.QuickRung).
 - The server's rescue and rewards never wait. The server decides full or quick (the payload's Full, the same
   RouletteRules.IsFull) and keeps the next block on its sled until a full reveal has shown its creature
   (RouletteRules.HoldSeconds), so a quick block (a head start's) can't break and cut it off. The block holds only for
   the full version's build-up; a rescue after the creature has shown ends the reveal and plays its own (never queued).
 - The sound of the result: the bloom (AudioConfig.Roulette.Bloom, its level RouletteRules.RevealLevel) starts BloomPop
   before the fill so its pop lands on it, with the rescue jingle (and the Christmas sleigh bells: IceBlocks.Jingle) on
   the pop; the quick version has the short bloom and the jingle too. The shatter leaves your own jingle out while a
   reveal plays (view.revealSounds). The music comes back up once the bloom has finished, not under it.
 - The grand reveal (RouletteRules.Grand: every Legendary and Mythic, always the full version whatever the odds; its
   world side in GrandReveal, its numbers in RouletteConfig.Grand, its sounds in AudioConfig.Grand): a longer build-up
   (the riser, the sky darkening, ground pulses, beams out of the cracks, the camera circling in), the roulette's tease
   (a giant silhouette, a lesser one with its "almost" note, then real silence: the music fully ducked), the landing
   (the hit, a white-gold slam, the shockwave, the camera punch, slow motion, "LEGENDARY!" / "MYTHIC!" letter by letter),
   the ladder, then the reveal: the creature rises out of the light in the world with its flourish and voice, the camera
   tilts up to it, the fanfare (the rescue jingle and sleigh bells under its end). The music comes back after the
   fanfare. Reduced effects: no camera moves, no slow motion, no climb (the final rung's word and sting); the text,
   colours and sound stay.
 - Tap, click or a gamepad button skips to the result; a window that opens ends it at once.
 - Nothing big draws over it (Banners.Hold): the rescue banner, the Book card and the toasts follow it.
 - Studio: the client's Workspace attribute StudioRevealAt (seconds) pins its clock (frame strips).

  RescueReveal.Start()                       hooks it into IceBlocks
  RescueReveal.LabelFor(creatureId) -> { HoldSeconds, State, Grand? }?   a full reveal playing for it: RescueMoment keeps
                                             the 3D creature hidden until it ends (State.done), so it never gives the
                                             result away before the roulette lands
  RescueReveal.Replay(payload)               debug: the reveal of payload (Force = "Full" | "Quick")
  RescueReveal.Demo(payload)                 debug: a roulette's key presses (Key = "A".."C") or the old ladder stings (Ladder)
  RescueReveal.Ladder(payload)               debug: the climb alone to payload.Rung (1-7) over a silhouette, no block
                                             (Sounds = "A" | "B": a candidate set; Reduced: reduced effects' version)
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Audio = require(ReplicatedStorage.Audio)
local AudioConfig = require(ReplicatedStorage.AudioConfig)
local CreatureConfig = require(ReplicatedStorage.CreatureConfig)
local RevealRules = require(ReplicatedStorage.RevealRules)
local IceLooks = require(ReplicatedStorage.IceLooks)
local RouletteConfig = require(ReplicatedStorage.RouletteConfig)
local RouletteRules = require(ReplicatedStorage.RouletteRules)
local UIKit = require(ReplicatedStorage.UIKit)
local VariantConfig = require(ReplicatedStorage.VariantConfig)
local VariantRules = require(ReplicatedStorage.VariantRules)
local TitleRules = require(ReplicatedStorage.TitleRules)

-- A result's tag over its "1 in X": its variant's name ("CRYSTAL") in the variant's colour (its title is the small word
-- under the number: titleWord)
local function resultTag(result): (string?, Color3?)
	local variant = VariantRules.Get(result.Variant)
	if variant.Id == "Normal" then
		return nil, nil
	end
	return string.upper(variant.Name), VariantConfig.BadgeColours[variant.Id]
end

-- A step's title as the small word under its "1 in X" ("Sleepy", "Royal"), white for a Common title and in the tier's
-- sticker colour from Rare up; none on a guaranteed reveal (the first run's guaranteed Rare shows no odds and no titles)
local function titleWord(state, titleId: string?): (string?, Color3?)
	local shown = RouletteRules.Shown({ Title = titleId }, state and state.guaranteed)
	if not shown.Title then
		return nil, nil
	end
	local tier = TitleRules.TierOf(titleId)
	return shown.Title, if shown.TitleTier >= 2 and tier then tier.Colour else Color3.new(1, 1, 1)
end
local Banners = require(script.Parent.Banners)
local ClientState = require(script.Parent.ClientState)
local Effects = require(script.Parent.Effects)
local GrandReveal = require(script.Parent.GrandReveal)
local IceBlocks = require(script.Parent.IceBlocks)
local RouletteView = require(script.Parent.RouletteView)

local RescueReveal = {}

local player = Players.LocalPlayer
local TIMING = RouletteConfig.Timing
local QUICK = RouletteConfig.Quick
local SOUND = AudioConfig.Roulette
local CLIMB = RouletteConfig.Climb
local GRAND_SOUND = AudioConfig.Grand
local HIDDEN_GUIS = { "HUD", "ShatterOffer" } -- hidden during the full version
local IS_STUDIO = RunService:IsStudio()

local rescues = {} -- [creature id] = the latest Rescue payload for it
local holds = {} -- [creature id] = { HoldSeconds } for RescueMoment
local current = nil
local lastFullAt = nil -- (os.clock() of the last full reveal)
local duckToken = 0 -- (a later reveal's duck isn't lifted by an earlier one's delayed return)
-- (the Rescue event comes just before the block's attributes change: the banners are held from it, so the rescue banner
-- RescueMoment shows for the same event waits for the reveal; released if no reveal starts)
local earlyHold = nil
local EARLY_HOLD_SECONDS = 1.5

local SKIP_AFTER = 0.25 -- seconds before a tap can skip (the tap that broke the block mustn't)
local CRACK_COLOUR = Color3.fromRGB(225, 245, 255)

local function log(text: string)
	if IS_STUDIO then
		print("[Reveal] " .. text)
	end
end

local function rarityOf(creatureId: string): string
	local creature = CreatureConfig.Get(creatureId)
	return creature and creature.Rarity or "Common"
end

local function rimColour(candidate): Color3
	if candidate.Variant and candidate.Variant ~= "Normal" then
		return VariantConfig.BadgeColours[candidate.Variant] or Color3.new(1, 1, 1)
	end
	return IceLooks.RarityColors[rarityOf(candidate.CreatureId)] or Color3.new(1, 1, 1)
end

-- The "1 in X" shown: the real odds of that exact result, as rolled (creature x variant x title: the server's number
-- for the result, each candidate's own worked out the same way, RouletteRules.Candidates). A guaranteed reveal (the
-- first run's guaranteed Rare) shows none: its candidates nothing (RouletteRules.Shown), its result "Guaranteed!" with
-- the gift badge (RevealRules.Label; resultLabel)

-- the result's line and whether the gift badge shows beside it
local function resultLabel(state): (string, boolean)
	return RevealRules.Label(state.result.Shown, state.guaranteed)
end

-- the card's top lines for a candidate: "1 in X" in its colour (the clover when luck raised it), a variant's name above
-- it, its title under it
local function showCandidate(state, candidate)
	local view = state.ui
	view:Show(candidate.CreatureId, rimColour(candidate))
	local variant = VariantRules.Get(candidate.Variant)
	local tag = if variant.Id ~= "Normal" then string.upper(variant.Name) else nil
	local shown = RouletteRules.Shown(candidate, state.guaranteed)
	view:OneIn(shown.Text, IceLooks.RarityColors[rarityOf(candidate.CreatureId)] or Color3.new(1, 1, 1), tag,
		VariantConfig.BadgeColours[variant.Id], shown.Clover)
	view:TitleWord(titleWord(state, candidate.Title))
end

------------------------------------------------------------------------------------------------------------------------
-- The build-up on the real block: glowing cracks spread over it and it trembles harder and harder (full version only).

local function addCrack(state)
	local block = state.block.block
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
		bar.Color = state.crackColour
		bar.Size = Vector3.new(0.14, length * (0.6 + k * 0.3), 0.08)
		local twist = angle + (k - 0.5) * 0.9
		local offset = (Vector3.yAxis * math.cos(twist) + side * math.sin(twist)) * length * 0.3 * (k * 2 - 1)
		bar.CFrame = block.CFrame * CFrame.lookAt(at + offset, at + offset + normal) * CFrame.Angles(0, 0, twist)
		bar.Parent = Effects.Folder()
		table.insert(state.cracks, { part = bar, local_ = block.CFrame:ToObjectSpace(bar.CFrame) })
	end
end

local function clearCracks(state)
	for _, crack in state.cracks do
		crack.part:Destroy()
	end
	table.clear(state.cracks)
end

-- The ice bursts: the block shatters and the next one comes in (IceBlocks.Break)
local function breakBlock(state)
	if state.broken then
		return
	end
	state.broken = true
	clearCracks(state)
	if state.block then
		IceBlocks.Break(state.block)
		if state.replay then
			IceBlocks.Rebuild(state.block) -- (a debug replay: the block wasn't really broken)
		end
	end
	Audio.Play("RevealBurst")
	if state.full then
		Effects.Shake(0.5 + state.tier * 0.08, 0.4)
	end
	log(string.format("burst at %.2f s", state.t))
end

------------------------------------------------------------------------------------------------------------------------
-- The camera, the HUD and the music (full version)

local function saveScene(state)
	local camera = Workspace.CurrentCamera
	state.camera = { type = camera.CameraType, subject = camera.CameraSubject, cframe = camera.CFrame, fov = camera.FieldOfView }
	camera.CameraType = Enum.CameraType.Scriptable
	state.hud = {} -- the HUD and the Shatter Now offer hide while the overlay is up
	for _, name in HIDDEN_GUIS do
		local gui = player.PlayerGui:FindFirstChild(name)
		if gui and gui:IsA("ScreenGui") then
			table.insert(state.hud, { gui = gui, enabled = gui.Enabled })
			gui.Enabled = false
		end
	end
	duckToken += 1
	state.duckToken = duckToken
	Audio.DuckMusic(SOUND.MusicDuckDb)
end

-- The music comes back up once the bloom has finished (never under it)
local function unduck(state)
	if not state.full or state.unducked then
		return
	end
	state.unducked = true
	local left = if state.bloomEnds then state.bloomEnds - state.t else 0
	if left <= 0.02 then
		Audio.DuckMusic(nil)
		return
	end
	local token = state.duckToken
	task.delay(left, function()
		if duckToken == token then
			Audio.DuckMusic(nil)
		end
	end)
end

local function showHud(state)
	for _, entry in state.hud or {} do
		entry.gui.Enabled = entry.enabled
	end
	state.hud = nil
end

local function restoreScene(state)
	if state.camera then
		local camera = Workspace.CurrentCamera
		camera.CameraType = state.camera.type
		camera.CameraSubject = state.camera.subject
		camera.CFrame = state.camera.cframe
		camera.FieldOfView = state.camera.fov
		state.camera = nil
	end
	showHud(state)
	unduck(state)
end

local function easeInOut(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- The grand reveal's camera: circling in over the build-up, a punch at the slam, then on to the risen creature, tilting
-- up to show its size, and back exactly where it was as the bars leave. Reduced effects: it doesn't move.
local function grandCamera(state)
	local saved = state.camera
	if state.reduced then
		return
	end
	local grand = RouletteConfig.Grand[state.grand]
	local line, t = state.line, state.t
	local camera = Workspace.CurrentCamera
	local from, focus = saved.cframe, state.focus
	local offset = from.Position - focus
	local circle = math.rad(grand.Orbit) * easeInOut(t / math.max(line.Landed, 0.1))
	local around = CFrame.Angles(0, circle, 0):VectorToWorldSpace(offset)
	local push = grand.Push * easeInOut(t / math.max(line.Break, 0.1))
	local fov = saved.fov
	if state.slamAt and t >= state.slamAt then
		local kick = math.exp(-(t - state.slamAt) * 6) * math.min(1, (t - state.slamAt) * 25)
		push += grand.Punch * kick
		fov -= grand.PunchFov * kick
	end
	local cf = CFrame.lookAt(focus + around * (1 - push), focus)
	if state.fx and t >= line.Reveal then
		local framed = state.fx:Frame(easeInOut((t - line.Reveal) / math.max(line.Leave - line.Reveal, 0.1)), saved.fov)
		if framed then
			cf = cf:Lerp(framed, easeInOut((t - line.Reveal) / 0.9))
		end
	end
	if t >= line.Leave then
		local back = easeInOut((t - line.Leave) / TIMING.Camera.Out)
		cf = cf:Lerp(from, back)
		fov += (saved.fov - fov) * back
	end
	camera.CFrame = cf
	camera.FieldOfView = fov
end

local function stepCamera(state)
	if not state.camera then
		return
	end
	if state.grand then
		grandCamera(state)
		return
	end
	local line = state.line
	local inward = easeInOut(state.t / TIMING.Camera.In)
	local back = easeInOut((state.t - line.Leave) / TIMING.Camera.Out)
	local push = TIMING.Camera.Push * inward * (1 - back)
	local from = state.camera.cframe
	local focus = state.focus
	local position = from.Position:Lerp(focus, push)
	local look = from.LookVector:Lerp((focus - from.Position).Unit, math.min(1, push * 2.5))
	Workspace.CurrentCamera.CFrame = CFrame.lookAt(position, position + look)
end

------------------------------------------------------------------------------------------------------------------------

local function finish(state, why: string?)
	if state.done then
		return
	end
	state.done = true
	log(string.format("%s %s ended at %.2f s (%s)", state.result.CreatureId, if state.full then "full" else "quick", state.t, why or "done"))
	breakBlock(state)
	clearCracks(state)
	if state.full then
		Effects.SetRevealFocus(nil)
	end
	if state.grand and state.line and state.t < state.line.Break then
		Audio.Stop(`GrandRiser{state.grand}`, 0.3) -- (ended during its build-up)
	end
	if state.fx then
		state.handoff = state.fx:Destroy() -- (RescueMoment takes the creature on from where it stood)
		state.fx = nil
	end
	if state.hidBlock then
		IceBlocks.ShowNext(state.hidBlock) -- (the next block fades in now)
		state.hidBlock = nil
	end
	if not state.jingled and why ~= "another rescue" then
		state.jingled = true -- (the reveal ended before its fill: the rescue still sounds)
		IceBlocks.Jingle(state.result.CreatureId)
	end
	restoreScene(state)
	if state.connection then
		state.connection:Disconnect()
	end
	if state.input then
		state.input:Disconnect()
	end
	if state.ui then
		state.ui:Destroy()
		state.ui = nil
	end
	if state.held then
		state.held = false
		Banners.Release()
	end
	if current == state then
		current = nil
	end
end

local function pressSound(index: number, count: number)
	local progress = (index - 1) / math.max(1, count - 2)
	local speed = SOUND.FastSpeed + (SOUND.SlowSpeed - SOUND.FastSpeed) * progress
	Audio.Play("RoulettePress" .. SOUND.Press, { Volume = 1 + SOUND.SlowBoost * progress, Speed = speed })
end

-- A jump's sound: the riser, the landing hit Climb.Lead in, the rung's sting (the result's own rung: its full sting)
local function jumpSound(state, visit)
	Audio.Play(`Climb{if visit.Final then "Final" else "Step"}{state.climbSet}{visit.Rung}`)
end

-- A rung the climb reached (a visit of line.Climb): its celebrations (the ladder and the centre word are drawn by
-- RouletteView:Climb from the clock). Reduced effects: only its word under the card (the final rung's), no celebrations.
local function rung(state, visit, quiet: boolean?)
	local entry = RouletteRules.Rung(visit.Rung)
	if not entry then
		return
	end
	if not state.climbs then
		state.ui:Word(entry.Text, entry.Colour)
		log(string.format("rung %d %s at %.2f s (its word only)", visit.Rung, entry.Text, state.t))
		return
	end
	if entry.Rays then
		state.ui:Rays(entry.Colour)
	end
	if entry.Flash and not quiet then
		state.ui:Flash(if entry.Burst then 1 else 0.6)
	end
	if entry.Confetti and not state.confettied then
		state.confettied = true
		state.ui:Confetti()
	end
	if entry.Burst and not quiet then
		state.ui:Burst(entry.Colour)
		Effects.Shake(0.9, 0.6)
	end
	log(string.format("rung %d %s at %.2f s", visit.Rung, entry.Text, state.t))
end

-- The bloom: started BloomPop before the fill so its pop lands on it (full version)
local function bloom(state)
	if state.bloomed then
		return
	end
	state.bloomed = true
	state.bloomAt = state.t
	Audio.Play(`RevealBloom{SOUND.Bloom}{state.level}`)
	local lengths = SOUND.BloomSeconds[SOUND.Bloom] or {}
	state.bloomEnds = state.t + (lengths[state.level] or 1.5)
end

-- The jingle on the bloom's pop (late by what's left of the lead when a skip brought the fill early)
local function jingle(state)
	if state.jingled then
		return
	end
	state.jingled = true
	local wait = if state.bloomAt then math.max(0, state.bloomAt + SOUND.BloomPop - state.t) else 0
	if wait > 0.02 then
		task.delay(wait, IceBlocks.Jingle, state.result.CreatureId)
	else
		IceBlocks.Jingle(state.result.CreatureId)
	end
end

local function reveal(state)
	if state.revealed then
		return
	end
	state.revealed = true
	state.revealAt = state.t
	local grand = state.grand and RouletteConfig.Grand[state.grand]
	if grand then
		-- the fanfare (the music stays fully ducked until it ends), the rescue jingle and sleigh bells under its end
		local length = (GRAND_SOUND.FanfareSeconds[GRAND_SOUND.Style] or {})[state.grand] or 5
		Audio.Play(`GrandFanfare{GRAND_SOUND.Style}{state.grand}`)
		Audio.DuckMusic(GRAND_SOUND.FullDuckDb)
		state.bloomEnds = state.t + length
		state.jingled = true
		task.delay(math.max(0, length - grand.JingleLead), IceBlocks.Jingle, state.result.CreatureId)
		if state.fx then
			state.fx:Rise(state.t)
		end
	elseif state.full then
		bloom(state)
		jingle(state)
	end
	local result = state.result
	local ui = state.ui
	ui:Show(result.CreatureId, rimColour(result))
	ui:Reveal(result.CreatureId, result.Variant, false)
	local creature = CreatureConfig.Get(result.CreatureId)
	local variant = VariantRules.Get(result.Variant)
	local colour = IceLooks.RarityColors[creature and creature.Rarity or "Common"] or Color3.new(1, 1, 1)
	local text, gift = resultLabel(state)
	ui:OneIn(text, colour, nil, nil, state.lucky, gift)
	ui:TitleWord(titleWord(state, result.Title))
	if state.full then
		-- "Royal Frosted Seal Pup": title, variant, creature
		local name = TitleRules.Name(creature and creature.Name or result.CreatureId, variant.Id, result.Title)
		local sub = string.upper(creature and creature.Rarity or "")
		if variant.Id ~= "Normal" then
			sub = `{string.upper(variant.Name)} x{variant.Bonus}  ·  {sub}`
		end
		local tier = TitleRules.TierOf(result.Title)
		if tier and tier.Tier >= 2 then
			sub = `{string.upper(tier.Name)} TITLE  ·  {sub}`
		end
		ui:Name(name, if variant.Id ~= "Normal" then (VariantConfig.BadgeColours[variant.Id] or colour) else colour, sub, colour)
		if grand then
			ui:NameStyle(if grand.Rainbow then "Rainbow" else "Gold")
		end
		ui:Bump(0.8)
	end
	log(string.format("reveal at %.2f s", state.t))
end

-- The grand landing: a white-gold (Mythic: bright white) slam, the shockwave and eruption (GrandReveal), the title
-- slammed on letter by letter over the final "1 in X", the creature filling in on the card
local function slam(state)
	if state.slammed then
		return
	end
	state.slammed = true
	state.slamAt = state.t
	local grand = RouletteConfig.Grand[state.grand]
	local result, ui = state.result, state.ui
	ui:Flash(1, grand.Flash)
	ui:Show(result.CreatureId, rimColour(result))
	ui:Reveal(result.CreatureId, result.Variant, false)
	local colour = IceLooks.RarityColors[rarityOf(result.CreatureId)] or Color3.new(1, 1, 1)
	local text, gift = resultLabel(state)
	ui:OneIn(text, colour, nil, nil, state.lucky, gift)
	ui:TitleWord(titleWord(state, result.Title))
	ui:Title(grand.Title, if grand.Rainbow then "Rainbow" else "Gold", grand.LetterGap)
	ui:Burst(GrandReveal.Colour(state.grand, os.clock(), 1))
	ui:Bump(1.6)
	if state.fx then
		state.fx:Slam(state.t)
	end
	log(string.format("slam at %.2f s", state.t))
end

local function step(state, dt: number)
	-- (Studio: the Workspace attribute StudioRevealAt, seconds, pins the clock there for frame-by-frame pictures)
	local pinned = IS_STUDIO and Workspace:GetAttribute("StudioRevealAt")
	state.t = if type(pinned) == "number" then pinned else state.t + dt
	local t = state.t
	if UIKit.AnyWindowOpen() then
		finish(state, "a window opened")
		return
	end
	local ui = state.ui
	if not state.full then
		-- the quick version: pop, fill (the short bloom's pop and the jingle on it), a beat, fade
		if t >= QUICK.Pop then
			jingle(state)
		end
		-- reduced effects: the final rung's word under the card and its sting (its hit on ReducedWordAt), no ladder
		if state.quickRung > 0 and not state.quickRungSounded and t >= CLIMB.ReducedWordAt - CLIMB.Lead then
			state.quickRungSounded = true
			jumpSound(state, { Rung = state.quickRung, Final = true })
		end
		if state.quickRung > 0 and not state.quickRungShown and t >= CLIMB.ReducedWordAt then
			state.quickRungShown = true
			rung(state, { Rung = state.quickRung, Final = true })
		end
		ui:Fill((t - QUICK.Pop) / QUICK.Fill)
		ui:Fade((t - (state.ends - QUICK.Fade)) / QUICK.Fade)
		ui:Step(dt)
		if t >= state.ends then
			finish(state)
		end
		return
	end
	local line = state.line
	-- the bars and the backdrop
	ui:Bars(math.min(t / TIMING.Bars.In, 1 - (t - line.Leave) / TIMING.Bars.Out))
	local backdrop = math.min((t - line.Break) / 0.3, 1 - (t - line.Leave) / TIMING.Bars.Out)
	if state.grand then
		backdrop = math.min(backdrop, 1 - (t - line.Reveal) / 0.5) -- (the grand reveal's creature is in the world)
	end
	ui:Backdrop(backdrop)
	stepCamera(state)
	if state.fx then
		state.fx:Step(t, dt)
	end
	if not state.broken then
		-- the build-up: the block trembles harder and harder, cracks of light spread, the crackle quickens
		local share = math.clamp(t / line.Break, 0, 1)
		state.shake = (state.tremble / 2.5) * (0.25 + 0.75 * share ^ 1.6)
		while #state.cracks < math.floor(state.crackCount * share) * 2 do
			addCrack(state)
		end
		local block = state.block.block
		for _, crack in state.cracks do
			crack.part.CFrame = block.CFrame * crack.local_
		end
		if t >= state.nextCrack then
			Audio.Play(if share > 0.6 then "Crack3" elseif share > 0.3 then "Crack2" else "Crack1",
				{ Volume = (0.25 + 0.35 * share) * (if state.grand then 0.6 else 1), Speed = 0.9 + 0.3 * share })
			state.nextCrack = t + math.max(0.1, 0.4 - 0.3 * share)
		end
		if t >= line.Break then
			breakBlock(state)
		end
	end
	-- the roulette: each step at its time; a key press each, the landing press on the last
	if t >= line.Break and not state.popped then
		state.popped = true
		showCandidate(state, state.candidates[1])
		ui:Bump(1)
	end
	while not state.revealed and state.stepIndex < #line.Steps and t >= line.Steps[state.stepIndex + 1] do
		state.stepIndex += 1
		local index = state.stepIndex
		local candidate = state.candidates[index]
		showCandidate(state, candidate)
		if index == #line.Steps then
			Audio.Play("RouletteLand" .. SOUND.Press)
			ui:Bump(1.2)
		elseif state.grand and index == #line.Steps - 1 then
			-- the near miss: a lesser one, its "almost" note, then real silence until the landing
			pressSound(index, #line.Steps)
			Audio.Play("GrandAlmost")
			Audio.DuckMusic(GRAND_SOUND.FullDuckDb)
			Audio.Hush(math.max(0, line.Slam - GRAND_SOUND.HitLead - t)) -- (no other sound until the hit's swell)
			ui:Bump(0.2)
		else
			pressSound(index, #line.Steps)
			ui:Bump(0.35)
		end
	end
	-- the grand landing: the hit (its swell first), the slam, the card filling in, the giant's voice
	if state.grand then
		if not state.hit and t >= line.Slam - GRAND_SOUND.HitLead then
			state.hit = true
			Audio.Play(`GrandHit{GRAND_SOUND.Style}{state.grand}`)
		end
		if not state.slammed and t >= line.Slam then
			slam(state)
		end
		if state.slammed and not state.revealed then
			ui:Fill((t - state.slamAt) / TIMING.Fill)
		end
		if state.revealed and not state.voiced and t >= line.Reveal + RouletteConfig.Grand[state.grand].VoiceAt then
			state.voiced = true
			local voice = GRAND_SOUND.Voices[state.result.CreatureId]
			if voice then
				Audio.Play(voice)
			end
		end
	end
	-- the luck ladder's climb: each jump's sound Climb.Lead before it lands (its riser), then the rung
	local climb = line.Climb
	while not state.revealed and not state.skipped and state.climbSound < #climb and t >= climb[state.climbSound + 1].At - CLIMB.Lead do
		state.climbSound += 1
		jumpSound(state, climb[state.climbSound])
	end
	while not state.revealed and state.rungIndex < #climb and t >= climb[state.rungIndex + 1].At do
		state.rungIndex += 1
		rung(state, climb[state.rungIndex])
	end
	if #climb > 0 and state.climbs then
		ui:Climb(t, climb, { Ladder = true, Words = true, From = math.max(0, climb[1].At - TIMING.Land),
			Reveal = if state.revealed then state.revealAt else nil })
	end
	-- the reveal (its bloom starts just before, so the pop lands on the fill)
	if t >= line.Reveal - SOUND.BloomPop and not state.grand then -- (the grand reveal has its fanfare instead)
		bloom(state)
	end
	if t >= line.Reveal then
		reveal(state)
		ui:Fill((t - line.Reveal) / TIMING.Fill)
		if state.grand then
			ui:HideCard((t - line.Reveal) / 0.5)
			ui:TitleFade((t - line.Reveal - 0.9) / 0.4)
		end
	end
	if t >= line.Leave then
		ui:Fade((t - line.Leave) / TIMING.Bars.Out)
		if not state.leaving then
			state.leaving = true
			unduck(state)
			showHud(state)
		end
	end
	ui:Step(dt)
	if t >= line.End then
		finish(state)
	end
end

-- A skip reaches the climb's top at once: every rung up to the result's lit, its word, the padlocks; no stings
local function finishClimb(state)
	local climb = state.line.Climb
	if #climb == 0 or state.rungIndex >= #climb then
		return
	end
	for index, visit in climb do
		visit.At = if index < #climb then state.t - 5 else state.t
	end
	state.rungIndex = #climb
	state.climbSound = #climb
	rung(state, climb[#climb], true)
end

-- A tap: straight to the result (the full version), or the end (the quick one)
local function skip(state)
	if state.done or state.t < SKIP_AFTER then
		return
	end
	if not state.full then
		state.ends = math.min(state.ends, state.t + 0.1)
		return
	end
	if state.skipped then
		state.line.Leave = math.min(state.line.Leave, state.t)
		state.line.End = state.line.Leave + TIMING.Bars.Out
		return
	end
	state.skipped = true
	breakBlock(state)
	local line = state.line
	if state.grand then
		-- straight to the result: the landing now (if it hasn't come), then the creature rising
		local grand = RouletteConfig.Grand[state.grand]
		Audio.Stop(`GrandRiser{state.grand}`, 0.25)
		if not state.slammed then
			state.stepIndex = #line.Steps
			Audio.DuckMusic(GRAND_SOUND.FullDuckDb)
			if not state.hit then
				state.hit = true
				Audio.Play(`GrandHit{GRAND_SOUND.Style}{state.grand}`)
			end
			line.Slam = state.t
			slam(state)
			finishClimb(state) -- (none below "Super Lucky!": the title is the peak)
		end
		if not state.revealed then
			line.Reveal = math.max(state.t, (state.slamAt or state.t) + 0.6)
		end
		line.Leave = math.min(line.Leave, line.Reveal + grand.SkipTail)
		line.End = line.Leave + TIMING.Bars.Out
		log(string.format("skipped at %.2f s", state.t))
		return
	end
	if not state.revealed then
		-- the climb's top at once (no stings), the landing press, the result
		if not state.popped then
			state.popped = true
		end
		state.stepIndex = #line.Steps
		Audio.Play("RouletteLand" .. SOUND.Press)
		finishClimb(state)
		line.Reveal = state.t
		reveal(state)
	end
	line.Leave = math.min(line.Leave, state.t + TIMING.Fill + TIMING.SkipTail)
	line.End = line.Leave + TIMING.Bars.Out
	log(string.format("skipped at %.2f s", state.t))
end

-- Starts the reveal of a rescue (payload: the server's Rescue event). blockView: your block's IceBlocks view, to hold
-- for the build-up (nil: nothing to hold). Returns the state when it holds the block.
local function begin(payload, blockView, force: string?)
	local interrupted = false
	if current then
		interrupted = not current.broken
		finish(current, "another rescue") -- (never queued: the current one ends, its banner follows)
	end
	if UIKit.AnyWindowOpen() then
		log("not played: a window is open")
		if earlyHold then
			earlyHold = nil
			Banners.Release()
		end
		return nil
	end
	-- OneIn: what the rules follow (creature x variant; a Mythic title's own odds when rarer); Shown: the exact result's
	-- real odds (creature x variant x title), the "1 in X" on screen
	local result = { CreatureId = payload.CreatureId, Variant = VariantRules.IdOf(payload.Variant), OneIn = payload.OneIn,
		Title = TitleRules.IdOf(payload.Title), Shown = payload.ExactOneIn or payload.OneIn }
	local reduced = Effects.Reduced() or payload.Reduced == true
	local fullArgs = {
		Rarity = rarityOf(result.CreatureId),
		Reduced = reduced,
		First = payload.First == true,
		FirstVariant = payload.FirstVariant == true,
		OneIn = result.OneIn,
		SinceLast = if lastFullAt then os.clock() - lastFullAt else nil,
		HeadStart = payload.HeadStart == true,
		Present = payload.Present == true,
	}
	local full, why = RouletteRules.IsFull(fullArgs)
	if type(payload.Full) == "boolean" and full ~= payload.Full and not reduced then
		-- the server decided (it holds the next block for a full reveal): follow it, so a full reveal is never cut
		-- off and a quick one never outlasts the block's wait
		full, why = payload.Full, "the server's call"
	end
	if force == "Full" then
		full, why = not reduced, "debug"
	elseif force == "Quick" then
		full, why = false, "debug"
	end
	local tier = RouletteRules.LadderTier(result.OneIn)
	-- reduced effects: the quick version, with the final rung's word and sting where the full one would have climbed
	local quickRung = if full then 0 else RouletteRules.QuickRung(fullArgs)
	if payload.LadderOnly and reduced then
		quickRung = tier
	end
	if quickRung > 0 then
		lastFullAt = os.clock() -- (it stands for a full one: the 20 s rule)
	end
	local grand = if full then RouletteRules.Grand(rarityOf(result.CreatureId)) else nil
	local state = {
		kind = if type(payload.Kind) == "string" then payload.Kind else "Normal",
		grand = grand,
		reduced = reduced,
		result = result,
		full = full,
		tier = tier,
		t = 0,
		shake = 0,
		cracks = {},
		nextCrack = 0,
		stepIndex = 1,
		rungIndex = 0,
		climbSound = 0,
		climbs = not reduced, -- (the ladder and the slammed words; reduced effects: the final rung's word only)
		climbSet = if payload.Sounds == "A" or payload.Sounds == "B" then payload.Sounds else SOUND.Climb,
		quickRung = quickRung,
		lucky = payload.OneInLucky == true and payload.Guaranteed ~= true,
		guaranteed = payload.Guaranteed == true, -- (the first run's guaranteed Rare: "Guaranteed!", never a "1 in X")
		replay = payload.Replay == true,
		level = RouletteRules.RevealLevel(rarityOf(result.CreatureId), result.Variant, result.OneIn),
	}
	if full then
		lastFullAt = os.clock()
		local kind = if type(payload.Kind) == "string" then payload.Kind else "Normal"
		local count = if grand then RouletteConfig.Grand[grand].Steps else RouletteRules.StepCount(tier)
		state.line = if payload.LadderOnly then RouletteRules.ClimbTimeline(tier)
			elseif grand then RouletteRules.GrandTimeline(grand, tier, reduced)
			else RouletteRules.Timeline(tier, count)
		Audio.Mark("RevealLine", { Grand = grand, Tier = tier, Line = state.line }) -- (Studio: the store video's sound log)
		state.candidates = (if grand then RouletteRules.GrandCandidates else RouletteRules.Candidates)({
			Chances = RouletteRules.CreatureChances(kind, tonumber(payload.Layer), tonumber(payload.Luck)),
			VariantLuck = if kind == "Normal" then tonumber(payload.Luck) or 1 else 1,
			-- (the landing: the real result with its real title, the exact odds and clover the final reveal shows)
			Result = { CreatureId = result.CreatureId, Variant = result.Variant, Title = result.Title, OneIn = result.Shown, Lucky = state.lucky },
			Count = if payload.LadderOnly then 2 else count,
			Random = math.random,
		})
		-- the block holds for the build-up (not when it broke while another reveal held the last one: that one is gone)
		if blockView and blockView.built and not interrupted then
			state.block = blockView
			state.focus = blockView.block.Position + Vector3.new(0, blockView.block.Size.Y * 0.1, 0)
			state.tremble = if grand then RouletteConfig.Grand[grand].Tremble else (TIMING.Tremble[tier + 1] or 3)
			state.crackCount = if grand then RouletteConfig.Grand[grand].Cracks else (TIMING.Cracks[tier + 1] or 6)
			state.crackColour = if tier >= 2 then (IceLooks.RarityColors[rarityOf(result.CreatureId)] or CRACK_COLOUR) else CRACK_COLOUR
		else
			-- nothing to hold: straight to the break
			local shift = state.line.Break
			for key, value in state.line do
				if type(value) == "number" then
					state.line[key] = value - shift
				end
			end
			for _, list in { state.line.Steps, state.line.Rungs, state.line.Pulses or {} } do
				for i, value in list do
					list[i] = value - shift
				end
			end
			for _, entry in state.line.Climb or {} do
				entry.At -= shift
			end
			state.broken = true
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			state.focus = if blockView then blockView.block.Position else (root and root.Position or Workspace.CurrentCamera.CFrame.Position)
		end
		state.ui = RouletteView.new(true, grand)
		saveScene(state)
		Effects.SetRevealFocus(state.focus) -- (flying ice crossing the silhouette fades: Effects.Flying)
		holds[result.CreatureId] = { HoldSeconds = state.line.End - state.line.Break, State = state, Grand = if grand then state else nil }
		if grand then
			local camera = Workspace.CurrentCamera.CFrame.Position
			local towards = camera - state.focus
			towards = Vector3.new(towards.X, 0, towards.Z)
			local block = blockView and blockView.block
			state.fx = GrandReveal.new({
				Kind = grand,
				Line = state.line,
				Focus = state.focus,
				Ground = if blockView then blockView.base.Position else state.focus,
				BlockSize = if block then block.Size else Vector3.new(8, 8, 8),
				ToCamera = if towards.Magnitude > 1e-3 then towards.Unit else Vector3.zAxis,
				CreatureId = result.CreatureId,
				Variant = result.Variant,
				Reduced = reduced,
			})
			if state.line.Break > 0 then
				Audio.Play(`GrandRiser{grand}`)
			end
			-- the next block (it arrives as usual on the server) stays invisible on your screen until the reveal ends: it
			-- framed the risen creature in a box
			if blockView then
				IceBlocks.HideNext(blockView)
				state.hidBlock = blockView
			end
		end
	else
		state.broken = true
		state.ends = QUICK.Pop + QUICK.Fill + QUICK.Hold + QUICK.Fade + (if quickRung > 0 then CLIMB.ReducedHold else 0)
		state.ui = RouletteView.new(false)
		state.ui:Show(result.CreatureId, rimColour(result))
		state.ui:Reveal(result.CreatureId, result.Variant, false)
		state.ui:Fill(0)
		local colour = IceLooks.RarityColors[rarityOf(result.CreatureId)] or Color3.new(1, 1, 1)
		local tag, tagColour = resultTag(result)
		local text, gift = resultLabel(state)
		state.ui:OneIn(text, colour, tag, tagColour, state.lucky, gift)
		state.ui:TitleWord(titleWord(state, result.Title))
		state.ui:Bump(1)
		Audio.Play("RouletteLand" .. SOUND.Press)
		-- the short bloom: its pop (QuickPop in) lands with the fill (QUICK.Pop)
		task.delay(math.max(0, QUICK.Pop - SOUND.QuickPop), Audio.Play, `RevealQuick{SOUND.Bloom}{state.level}`)
	end
	-- the shatter leaves your own jingle to this reveal (it plays at the fill)
	if blockView then
		blockView.revealSounds = true
	end
	if earlyHold then
		earlyHold = nil -- (the hold the Rescue event took is this reveal's)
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
	log(string.format("%s%s%s: %s (%s), tier %d, %s%s", if result.Title then result.Title .. " " else "", result.CreatureId,
		if result.Variant ~= "Normal" then " " .. result.Variant else "",
		if full then "full" else "quick", why, tier, (resultLabel(state)), if full then string.format(", %.1f s", state.line.End)
			elseif quickRung > 0 then `, its rung {quickRung}'s word` else ""))
	return if state.block then state else nil
end

-- Studio only (VideoTools.client, the store video): "Quick" or "Full" forces the next real rescue's version.
RescueReveal.ForceNext = nil :: string?

function RescueReveal.LabelFor(creatureId: string)
	local hold = holds[creatureId]
	holds[creatureId] = nil
	return hold
end

-- Debug (the F2 menu's "Reveal: replay"): the reveal of payload on your block now, as if it had broken (the block
-- isn't really broken: it is built again after the burst).
function RescueReveal.Replay(payload)
	local view = IceBlocks.View(player:GetAttribute("PlotIndex") or 0)
	if not CreatureConfig.Get(payload.CreatureId) then
		return
	end
	payload.Replay = true
	local state = begin(payload, if view and view.built and not view.reveal then view else nil, payload.Force)
	if state and view then
		view.reveal = state
		state.creatureId = payload.CreatureId
	end
end

-- Debug: a roulette's key presses at real speed in a style, or a ladder climb in a style (the candidates side by side)
function RescueReveal.Demo(payload)
	task.spawn(function()
		if payload.Key then
			local count = 12
			for index, gap in RouletteRules.Gaps(count, 2) do
				local progress = (index - 1) / math.max(1, count - 2)
				Audio.Play("RoulettePress" .. payload.Key, { Volume = 1 + SOUND.SlowBoost * progress, Speed = SOUND.FastSpeed + (SOUND.SlowSpeed - SOUND.FastSpeed) * progress })
				task.wait(gap)
			end
			Audio.Play("RouletteLand" .. payload.Key)
		elseif payload.Ladder then
			for index = 1, #RouletteConfig.Ladder do
				Audio.Play(`Ladder{payload.Ladder}{index}`)
				task.wait(TIMING.Rung + 0.25)
			end
		end
	end)
end

-- Debug ("Reveal: play the ladder climb", the Swing Lab's Climb buttons): the climb alone to a rung over a silhouette,
-- with the bars, the landing press and the reveal; nothing is rescued, no block breaks. payload: { Rung = 1..7,
-- Sounds = "A" | "B" (a candidate set; nil: AudioConfig.Roulette.Climb), Reduced = true (reduced effects' version),
-- CreatureId? }
function RescueReveal.Ladder(payload)
	local rungNumber = math.clamp(math.floor(tonumber(payload.Rung) or #RouletteConfig.Ladder), 1, #RouletteConfig.Ladder)
	local oneIn = RouletteConfig.Ladder[rungNumber].From * 1.7
	local creatureId = if type(payload.CreatureId) == "string" and CreatureConfig.Get(payload.CreatureId) then payload.CreatureId else "SnowBunny"
	begin({ CreatureId = creatureId, OneIn = oneIn, ExactOneIn = oneIn, Kind = "Normal", Layer = 1, Luck = 1, Replay = true,
		LadderOnly = true, Reduced = payload.Reduced == true, Sounds = payload.Sounds }, nil, "Full")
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
					if earlyHold == hold then -- (no reveal took it)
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
	ClientState.Event("RouletteDemo", function(payload)
		if type(payload) == "table" then
			RescueReveal.Demo(payload)
		end
	end)
	ClientState.Event("LadderClimb", function(payload)
		if type(payload) == "table" then
			RescueReveal.Ladder(payload)
		end
	end)
	IceBlocks.SetRevealer(function(view, creatureId: string)
		local payload = rescues[creatureId] or { CreatureId = creatureId }
		rescues[creatureId] = nil
		local force = RescueReveal.ForceNext -- (Studio: the store video's shot 3 asks for the quick version)
		RescueReveal.ForceNext = nil
		local state = begin(payload, view, force)
		if state then
			state.creatureId = creatureId
		end
		return state
	end)
end

-- (IceBlocks reads the held block's shake from its state: reveal.shake)
return RescueReveal
