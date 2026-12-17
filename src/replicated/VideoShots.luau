--[[
VideoShots: the store video's storyboard (Studio only; docs/GAME_DESIGN.md has no part in it): eight shots, each set up by
the debug action "Video: storyboard shot N" (VideoService.Shot on the server, VideoTools.client on your screen) and
started on a 3-second countdown, so a recorder (tools/record_video_shots.py) can film it in real time. Everything is
real gameplay: the server's real blocks, taps, rescues, reveals and building moments; only the camera is scripted.

Times are seconds from the shot's start (t = 0, Countdown seconds after the action). A take runs from -Handle to
Seconds + Tail, and a white sync flash fills the screen for FlashSeconds at FlashAt (inside the head handle: the editor
finds it to line the sound log up with the picture, and never uses those frames).

  VideoShots.Shots[n]            the shot's setup: Look (the day-night look), Wanderers (false: no pets wandering the plot), Hud ("Hide", "Game": the game's own HUD
                                 without the DEBUG/ADMIN buttons, "Moments": only the banners), Fov, Character ("Ring":
                                 at the ring round the ice, facing it; "Away": out of the picture; "Walk": walking From
                                 -> To across the plaza), Creature/Variant (the block), Await (the block waits for the
                                 final tap), Cracks ({ t, HP share }), Taps (times), Steps ({ t, owned } for Building),
                                 Attacks ({ t, building id }: that building's next attack starts then, as the Swing Lab's
                                 "now" button does), GameCamera (the game's own camera), Reveal ("Quick" or "Full": the
                                 reveal forced to that version), ...
  VideoShots.Camera(n, t, at) -> (position, lookAt)   the scripted camera, or nil for "the game's own" (shots 3, 6, ...)
      at: { Block = the block's centre and BlockSize its size, both in plot space (x, z from the ice's centre, +Z toward
      the plaza, y from the ground), Pads = { [building id] = its pad's centre in plot space }, Walker = the walking
      character's position (world, shot 7), Heading = its walking direction (world), Strike = the held tool's strike
      distance (SwingRules.StrikeDistance), or nil }
  VideoShots.Space(n)            "Plot" (Camera's points are in plot space) or "World"
  VideoShots.RingSpot(blockSize) the character's spot at the ring (plot space)
]]
local VideoShots = {}

VideoShots.Countdown = 3
VideoShots.Handle = 2.2 -- (seconds kept before t = 0)
VideoShots.Tail = 2.0 -- (and after the shot)
VideoShots.FlashAt = -2.45
VideoShots.FlashSeconds = 0.12

local AWAY = Vector3.new(-26, 0, 48) -- (plot space: behind the scripted cameras, out of the picture)

-- The video's music ("Jingle Bells", ChristmasPlaza, 126 bpm): shot 2's taps fall on its eighths, then its sixteenths.
VideoShots.Beat = 60 / 126

-- Shot 2's taps: one full Rhythm Streak cycle (SwingConfig.Streak: 4 x 8 = 32 counted contacts, the 32nd the
-- Crescendo): the first eight on eighth notes (about 4 a second: single swings), the other 24 on sixteenths (about 8 a
-- second: the fast chops), so the streak's notes climb the scale on the music's beats.
local function streakTaps(): { number }
	local list = {}
	local eighth, sixteenth = VideoShots.Beat / 2, VideoShots.Beat / 4
	for i = 0, 7 do
		table.insert(list, i * eighth)
	end
	for i = 0, 23 do
		table.insert(list, 8 * eighth + i * sixteenth)
	end
	return list
end

VideoShots.Shots = {
	{
		Id = "Hook", Label = "1 Hook: a glowing Mythic block in the Frozen Core, cracks spreading (low push-in)",
		Seconds = 4.0, Look = "Night", Hud = "Hide", Fov = 55, Character = "Away",
		Creature = "AuroraFox", Variant = "Normal",
		Cracks = { { 0.3, 0.74 }, { 0.95, 0.5 }, { 1.6, 0.27 }, { 2.25, 0.1 } }, AwaitAt = 2.9,
	},
	{
		Id = "Swings", Label = "2 The swings: the Comet Hammer builds a Rhythm Streak up the scale to a Crescendo (HUD on)",
		Seconds = 6.6, Look = "PinkDusk", Hud = "Game", Fov = 70, Character = "Ring",
		Creature = "MiniYeti", Variant = "Normal", HpShare = 0.62,
		Tool = 16, Taps = streakTaps(), Wanderers = false,
		Cuts = { 1.85, 4.0 },
	},
	{
		-- (v4: the full roulette, every step's title under its "1 in X", the ladder's climb; the game's own camera, so the
		-- reveal's push-in is the game's)
		Id = "Rescue", Label = "3 A rescue: the final tap on a Snow Bunny, its full roulette with every step's title, the ladder's climb",
		Seconds = 8.0, Look = "Day", Hud = "Game", Fov = 62, Character = "Ring", GameCamera = true,
		Creature = "SnowBunny", Variant = "Normal", Await = true, Reveal = "Full", SmallPets = 2,
		Taps = { 0.25 },
	},
	{
		-- (v4: the post pecks the ice at every tier: each evolution's peck is cued by the shot (Attacks: the attack starts
		-- then, as the Swing Lab's "now" button does), the peck itself the game's own; the camera beside the line from the
		-- pad to the block, both in the picture)
		Id = "Build", Label = "4 Build and evolve: an Ice Pick Post rises and pecks the ice, then evolves three times, pecking at each",
		Seconds = 4.6, Look = "PinkDusk", Hud = "Hide", Fov = 45, Character = "Away", AwayAt = Vector3.new(-34, 0, -26),
		Creature = "GlacierOtter", Variant = "Normal", HpShare = 0.85, Wanderers = false,
		Building = "IcePickPost", Steps = { { 0.1, 1 }, { 1.25, 10 }, { 2.35, 25 }, { 3.45, 50 } },
		Attacks = { { 0.7, "IcePickPost" }, { 1.6, "IcePickPost" }, { 2.7, "IcePickPost" }, { 3.8, "IcePickPost" } },
	},
	{
		-- (v4: by day, so the rise reads (v2's pink dusk went nearly black under the rise's darkening); the camera with the
		-- sun behind it; after the eruption the tower's first sunbeam burns the ice, cued as in shot 4)
		Id = "DarkTower", Label = "5 The dark tower: the Sun Mirror Tower rises as the Eclipse Tower by day, then its beam burns the ice",
		Seconds = 6.0, Look = "Day", Hud = "Moments", Fov = 70, Character = "Away", AwayAt = Vector3.new(-34, 0, 24),
		Creature = "GlacierOtter", Variant = "Normal", HpShare = 0.8,
		Building = "SunMirrorTower", Others = 50, Steps = { { 0, 100 } }, Wanderers = false,
		Attacks = { { 3.2, "SunMirrorTower" } },
	},
	{
		Id = "Roulette", Label = "6 The roulette: a real rescue of an Aurora Glacier Titan (the game's own reveal camera)",
		Seconds = 17.0, Look = "PinkDusk", Hud = "Game", Fov = 70, Character = "Ring",
		Creature = "SpiritWhale", Variant = "Aurora", Await = true, Taps = { 0.3 }, Wanderers = false,
	},
	{
		Id = "ShowOff", Label = "7 Showing off: night, walking the plaza with the four giants (slow fly-over)",
		Seconds = 4.0, Look = "Night", Hud = "Hide", Fov = 60, Character = "Walk",
		Giants = true, Dummies = true, WalkFrom = Vector3.new(-14, 0, 26), WalkTo = Vector3.new(-62, 0, 74), WalkAt = -1.2,
	},
	{
		Id = "EndCard", Label = "8 End card: a glowing ice block, still (the title goes on in the edit)",
		Seconds = 2.6, Look = "Night", Hud = "Hide", Fov = 50, Character = "Away",
		Creature = "AuroraFox", Variant = "Normal", Await = true,
	},

	-- The TikTok clips (tools/record_video_shots.py --tiktok, edited by tools/make_tiktok.py). Frame: "Portrait" (filmed
	-- on a 584 x 1038 portrait viewport, Roblox's top bar above the screen) or "Landscape" (1920 x 1080, cropped in the
	-- edit). Hud "Reveal": only the roulette reveal's overlay; "Window": only the screen named by Window.
	{
		Id = "TikTokPull", Label = "9 TikTok 1: a real rescue of a held Aurora Glacier Titan with a random title (the game's own reveal camera)",
		Seconds = 17.0, Look = "PinkDusk", Hud = "Reveal", Fov = 70, Character = "Ring", Frame = "Portrait", GameCamera = true,
		Creature = "SpiritWhale", Variant = "Aurora", Await = true, Taps = { 0.3 }, Wanderers = false,
	},
	{
		Id = "TikTokOdds", Label = "10 TikTok 2: the Luck window's VARIANTS odds (a plain player: no passes, no luck)",
		Seconds = 5.0, Look = "PinkDusk", Hud = "Window", Window = "LuckWindow", OpenLuck = "Variants", Fov = 70,
		Character = "Ring", Frame = "Landscape", GameCamera = true, Wanderers = false,
	},
	{
		Id = "TikTokShowcase", Label = "11 TikTok 2: an Absolute Zero Glacier Titan shown as a preview (a slow turn round it)",
		Seconds = 10.0, Look = "Night", Hud = "Hide", Fov = 50, Character = "Showcase", Frame = "Portrait", Wanderers = false,
		ShowPet = { Creature = "SpiritWhale", Variant = "AbsoluteZero" },
		-- (the pet at PetAt facing FaceTo; you stand well behind the camera, out of the picture)
		PetAt = Vector3.new(-30, 0, 34), FaceTo = Vector3.new(-60, 0, 70), StandAt = Vector3.new(-55, 0, 64),
	},
	{
		Id = "TikTokBefore", Label = "12 TikTok 3: your plot at minute 1 (the economy sim's save, 4 taps a second)",
		Seconds = 5.0, Look = "PinkDusk", Hud = "Hide", Fov = 72, Character = "Ring", Frame = "Portrait",
		State = "60", Reveal = "Quick", Taps = { 1.0, 1.25, 1.5, 1.75, 2.0, 2.25 },
	},
	{
		Id = "TikTokAfter", Label = "13 TikTok 3: the same plot at hour 2 (the economy sim's save, 4 taps a second: three dark towers)",
		Seconds = 5.0, Look = "PinkDusk", Hud = "Hide", Fov = 72, Character = "Ring", Frame = "Portrait",
		State = "7200", Reveal = "Quick", Taps = { 1.0, 1.25, 1.5, 1.75, 2.0, 2.25 },
	},
}

function VideoShots.Get(n: number)
	return VideoShots.Shots[n]
end

function VideoShots.Space(n: number): string
	return if n == 7 or n == 11 then "World" else "Plot"
end

-- Where an "Away" shot puts you (plot space): its own AwayAt, or behind the scripted camera.
function VideoShots.Away(n: number?): Vector3
	local shot = n and VideoShots.Shots[n]
	return shot and shot.AwayAt or AWAY
end

-- The character's spot in front of the ice, facing it: the held tool's strike distance out from the front face
-- (SwingRules.StrikeDistance: where a player stands to tap, so the first tap swings in place), else 5.7 studs.
function VideoShots.RingSpot(blockSize: Vector3, strike: number?): Vector3
	return Vector3.new(0, 0, blockSize.Z / 2 + (strike or 5.7))
end

-- Shot 4's angles, one per evolution, in studs from the pad: { along the pad->block line (negative: behind the pad),
-- out to its side (towards the plot's middle), up, where it looks (share of the way from the pad to the block), the
-- aim's height }: behind the post and to its side, the post in front on the left, the face it pecks beyond it
VideoShots.BuildAngles = {
	{ -9, 13, 6, 0.42, 4 },
	{ -12, 15, 8, 0.4, 5 },
	{ -13, 17, 10, 0.42, 5.5 },
	{ -17, 15, 12, 0.4, 6.5 },
}
-- Shot 5's camera: a wide view of the whole tower from its sunny side (the sun's direction turned Turn degrees, so the
-- block shows beside the tower), Distance studs out and Up studs high, aimed Aim studs up the tower; it pushes in Push
-- studs over the shot
VideoShots.TowerCamera = { Turn = 50, Distance = 54, Up = 9, Aim = 34, Push = 4 }

-- Smooth start and stop over [from, to] (0 before, 1 after).
function VideoShots.Ease(t: number, from: number, to: number): number
	local k = math.clamp((t - from) / (to - from), 0, 1)
	return k * k * (3 - 2 * k)
end

local function segment(t: number, cuts: { number }): (number, number)
	local index, start = 1, -math.huge
	for i, cut in cuts do
		if t >= cut then
			index, start = i + 1, cut
		end
	end
	return index, start
end

function VideoShots.Camera(n: number, t: number, at): (Vector3?, Vector3?)
	local shot = VideoShots.Shots[n]
	local block, size = at.Block, at.BlockSize
	local ring = VideoShots.RingSpot(size, at.Strike)
	if n == 1 then
		-- low and slow, from the front, gliding in towards the ice
		local e = VideoShots.Ease(t, -VideoShots.Handle, shot.Seconds + VideoShots.Tail)
		local from = Vector3.new(7.5, 2.6, block.Z + size.Z / 2 + 30)
		local to = Vector3.new(3, 3.2, block.Z + size.Z / 2 + 15)
		return from:Lerp(to, e), block + Vector3.new(0, size.Y * 0.2, 0)
	elseif n == 2 then
		-- over the right shoulder for the full swings, low on the left for the fast chops, then a wider front three-quarter
		-- for the Crescendo (the gold ring on the block); each drifts slowly
		local index, start = segment(t, shot.Cuts)
		local drift = math.max(0, t - math.max(start, -VideoShots.Handle))
		local floor = block.Y - size.Y / 2 -- (the top of the ice's mound, where you stand)
		local face = block.Z + size.Z / 2
		if index == 1 then
			return Vector3.new(6.4, floor + 6.6, ring.Z + 8.5 - drift * 0.3), Vector3.new(-1.2, block.Y - 1.0, face - 1)
		elseif index == 2 then
			return Vector3.new(-6.8 + drift * 0.3, floor + 2.6, ring.Z - 0.6), Vector3.new(0.6, floor + 3.6, face)
		end
		return Vector3.new(8.8 - drift * 0.3, floor + 4.4, ring.Z + 1.8), Vector3.new(-0.4, floor + 3.8, face + 0.9)
	elseif n == 3 then
		return nil, nil -- (v4: the game's own camera, so the full reveal's push-in is the game's)
	elseif n == 4 then
		-- behind the post and to its side, the face it pecks beyond it (VideoShots.BuildAngles); a cut to a new
		-- angle at each evolution, each drifting slowly along the line
		local pad = at.Pads[shot.Building]
		local cuts = {}
		for i = 2, #shot.Steps do
			cuts[i - 1] = shot.Steps[i][1]
		end
		local index, start = segment(t, cuts)
		local drift = math.max(0, t - math.max(start, -VideoShots.Handle))
		local line = Vector3.new(block.X - pad.X, 0, block.Z - pad.Z)
		local length = line.Magnitude
		local along = line.Unit
		local side = along:Cross(Vector3.yAxis) -- (for the front-right pad: towards the empty pads, inside the plot)
		local a = VideoShots.BuildAngles[math.min(index, #VideoShots.BuildAngles)]
		local position = pad + along * (a[1] + drift * 0.6) + side * a[2] + Vector3.new(0, a[3], 0)
		return position, pad + along * (length * a[4]) + Vector3.new(0, a[5], 0)
	elseif n == 5 then
		-- by day, from the tower's sunny side (v2's angle at dusk looked into the sun: a black tower on a bright sky): the
		-- whole tower, the block beside it for the sunbeam (at.Sun: the sun's direction in plot space)
		local pad = at.Pads[shot.Building]
		local c = VideoShots.TowerCamera
		local sun = if at.Sun then Vector3.new(at.Sun.X, 0, at.Sun.Z) else Vector3.zero
		if sun.Magnitude < 0.1 then
			sun = Vector3.new(pad.X - block.X, 0, pad.Z - block.Z) -- (no sun: from beyond the tower, away from the ice)
		end
		local angle = math.atan2(sun.Z, sun.X) + math.rad(c.Turn)
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local push = c.Push * VideoShots.Ease(t, -VideoShots.Handle, shot.Seconds + VideoShots.Tail)
		return pad + out * (c.Distance - push) + Vector3.new(0, c.Up, 0), pad + Vector3.new(0, c.Aim, 0)
	elseif n == 6 then
		return nil, nil -- (the game's own camera: the reveal's)
	elseif n == 7 then
		-- ahead of the walker, looking back at you, the giants following, the tree and the other plots' towers behind;
		-- it drifts back with you, rising slowly
		local walker = at.Walker
		local heading = at.Heading
		local side = heading:Cross(Vector3.yAxis)
		local rise = VideoShots.Ease(t, -VideoShots.Handle, shot.Seconds + VideoShots.Tail)
		local position = walker + heading * 24 + side * 4 + Vector3.new(0, 8 + 3 * rise, 0)
		return position, walker - heading * 5 + Vector3.new(0, 5, 0)
	elseif n == 8 then
		local floor = block.Y - size.Y / 2
		return Vector3.new(3, floor + 3.5, block.Z + size.Z / 2 + 26), block + Vector3.new(0, size.Y * 0.12, 0)
	elseif n == 11 then
		-- round the pet from its front, slowly, a little above its middle (at.Pet: its box's centre; at.PetSize; at.PetLook:
		-- the way it faces, flat)
		local pet, petSize = at.Pet, at.PetSize
		if not pet then
			return nil, nil
		end
		local e = VideoShots.Ease(t, -VideoShots.Handle, shot.Seconds + VideoShots.Tail)
		local look = at.PetLook or Vector3.zAxis
		local angle = math.atan2(look.X, look.Z) + math.rad(-40 + 52 * e)
		-- (far enough that the pet fills about the middle 40% of the portrait picture, room for captions above and below,
		-- and aimed a little to its right so the pet sits left of TikTok's buttons)
		local size = math.max(petSize.X, petSize.Y, petSize.Z)
		local radius = size * (2.7 - 0.2 * e)
		local position = pet + Vector3.new(math.sin(angle) * radius, petSize.Y * 0.25, math.cos(angle) * radius)
		local right = (pet - position).Unit:Cross(Vector3.yAxis).Unit
		return position, pet + right * size * 0.1 - Vector3.new(0, petSize.Y * 0.06, 0)
	elseif n == 12 or n == 13 then
		-- the plot from high on the plaza side, the ice in the middle and every pad in the picture; the same for both,
		-- easing in a little
		local e = VideoShots.Ease(t, -VideoShots.Handle, shot.Seconds + VideoShots.Tail)
		local floor = block.Y - size.Y / 2
		local from = Vector3.new(10, floor + 62, block.Z + 86)
		local to = Vector3.new(9, floor + 58, block.Z + 80)
		return from:Lerp(to, e), Vector3.new(-1, floor + 2, block.Z - 10)
	end
	return nil, nil
end

return VideoShots
