--[[
VideoShots: the store video's storyboard (Studio only; docs/GAME_DESIGN.md has no part in it): eight shots, each set up by
the debug action "Video: storyboard shot N" (VideoService.Shot on the server, VideoTools.client on your screen) and
started on a 3-second countdown, so a recorder (tools/record_video_shots.py) can film it in real time. Everything is
real gameplay: the server's real blocks, taps, rescues, reveals and building moments; only the camera is scripted.

Times are seconds from the shot's start (t = 0, Countdown seconds after the action). A take runs from -Handle to
Seconds + Tail, and a white sync flash fills the screen for FlashSeconds at FlashAt (inside the head handle: the editor
finds it to line the sound log up with the picture, and never uses those frames).

  VideoShots.Shots[n]            the shot's setup: Look (the day-night look), Hud ("Hide", "Game": the game's own HUD
                                 without the DEBUG/ADMIN buttons, "Moments": only the banners), Fov, Character ("Ring":
                                 at the ring round the ice, facing it; "Away": out of the picture; "Walk": walking From
                                 -> To across the plaza), Creature/Variant (the block), Await (the block waits for the
                                 final tap), Cracks ({ t, HP share }), Taps (times), Steps ({ t, owned } for Building),
                                 ...
  VideoShots.Camera(n, t, at) -> (position, lookAt)   the scripted camera, or nil for "the game's own" (shot 6)
      at: { Block = the block's centre and BlockSize its size, both in plot space (x, z from the ice's centre, +Z toward
      the plaza, y from the ground), Pads = { [building id] = its pad's centre in plot space }, Walker = the walking
      character's position (world, shot 7), Heading = its walking direction (world) }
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

local function every(from: number, to: number, gap: number): { number }
	local list = {}
	local t = from
	while t <= to do
		table.insert(list, t)
		t += gap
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
		Id = "Tapping", Label = "2 Tapping: the Thunder Hammer on the ice (three over-the-shoulder angles, HUD on)",
		Seconds = 3.4, Look = "Day", Hud = "Game", Fov = 70, Character = "Ring",
		Creature = "MiniYeti", Variant = "Normal", HpShare = 0.62,
		Tool = 12, Taps = every(-1.9, 3.4, 0.3),
		Cuts = { 1.0, 2.0 },
	},
	{
		Id = "Rescue", Label = "3 A first rescue: a Common's quick reveal, the pet joins the group",
		Seconds = 3.8, Look = "Day", Hud = "Game", Fov = 62, Character = "Ring",
		Creature = "SnowBunny", Variant = "Normal", Await = true, Reveal = "Quick", SmallPets = 2,
		Taps = { 0.25 },
	},
	{
		Id = "Build", Label = "4 Build and evolve: an Ice Pick Post rises, then Workshop, Frost-tech, Enchanted (orbit)",
		Seconds = 4.2, Look = "PinkDusk", Hud = "Hide", Fov = 62, Character = "Away", AwayAt = Vector3.new(-34, 0, -26),
		Building = "IcePickPost", Steps = { { 0.1, 1 }, { 1.05, 10 }, { 2.0, 25 }, { 2.95, 50 } },
	},
	{
		Id = "DarkTower", Label = "5 The dark tower: the Sun Mirror Tower rises as the Eclipse Tower (low angle, tilting up)",
		Seconds = 4.8, Look = "PinkDusk", Hud = "Moments", Fov = 72, Character = "Away", AwayAt = Vector3.new(-34, 0, 24),
		Building = "SunMirrorTower", Others = 50, Steps = { { 0, 100 } },
	},
	{
		Id = "Roulette", Label = "6 The roulette: a real rescue of an Aurora Glacier Titan (the game's own reveal camera)",
		Seconds = 16.5, Look = "PinkDusk", Hud = "Game", Fov = 70, Character = "Ring",
		Creature = "SpiritWhale", Variant = "Aurora", Await = true, Taps = { 0.3 },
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
}

function VideoShots.Get(n: number)
	return VideoShots.Shots[n]
end

function VideoShots.Space(n: number): string
	return if n == 7 then "World" else "Plot"
end

-- Where an "Away" shot puts you (plot space): its own AwayAt, or behind the scripted camera.
function VideoShots.Away(n: number?): Vector3
	local shot = n and VideoShots.Shots[n]
	return shot and shot.AwayAt or AWAY
end

-- The character's spot in front of the ice (5.7 studs out from the front face, outside the ring round it: the storyboard's
-- framing), facing the ice.
function VideoShots.RingSpot(blockSize: Vector3): Vector3
	return Vector3.new(0, 0, blockSize.Z / 2 + 4 + 1.7)
end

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
	local ring = VideoShots.RingSpot(size)
	if n == 1 then
		-- low and slow, from the front, gliding in towards the ice
		local e = VideoShots.Ease(t, -VideoShots.Handle, shot.Seconds + VideoShots.Tail)
		local from = Vector3.new(7.5, 2.6, block.Z + size.Z / 2 + 30)
		local to = Vector3.new(3, 3.2, block.Z + size.Z / 2 + 15)
		return from:Lerp(to, e), block + Vector3.new(0, size.Y * 0.2, 0)
	elseif n == 2 then
		-- over the right shoulder, then low on the left at the impact, then the right side in profile
		local index, start = segment(t, shot.Cuts)
		local drift = math.max(0, t - math.max(start, -VideoShots.Handle))
		local floor = block.Y - size.Y / 2 -- (the top of the ice's mound, where you stand)
		if index == 1 then
			return Vector3.new(3.4, floor + 4.6, ring.Z + 6.2 - drift * 0.5), Vector3.new(-0.4, block.Y + 0.5, block.Z)
		elseif index == 2 then
			return Vector3.new(-6.5 + drift * 0.4, floor + 2.2, ring.Z - 0.5), Vector3.new(0.6, floor + 3.8, ring.Z - 5.5)
		end
		return Vector3.new(9, floor + 3.6, ring.Z - 1.0 + drift * 0.4), Vector3.new(-0.5, floor + 3.4, ring.Z - 2.4)
	elseif n == 3 then
		-- the block, you and your pets from the front right, easing a little closer
		local e = VideoShots.Ease(t, -VideoShots.Handle, shot.Seconds + VideoShots.Tail)
		local floor = block.Y - size.Y / 2
		local position = Vector3.new(19, floor + 7.5, ring.Z + 10):Lerp(Vector3.new(16.5, floor + 6.8, ring.Z + 8.5), e)
		return position, Vector3.new(-3, floor + 3.8, ring.Z - 9)
	elseif n == 4 then
		-- round the pad, a hard cut to a new angle at each evolution
		local pad = at.Pads[shot.Building]
		local cuts = {}
		for i = 2, #shot.Steps do
			cuts[i - 1] = shot.Steps[i][1]
		end
		local index, start = segment(t, cuts)
		local toIce = Vector3.new(-pad.X, 0, -pad.Z).Unit
		local base = math.atan2(toIce.Z, toIce.X)
		-- (every angle on the ice's side of the pad, inside the plot: the gate and walls are behind the station)
		local offsets = { -0.7, 0.45, -0.25, 0.75 }
		local angle = base + offsets[math.min(index, #offsets)] + math.max(0, t - math.max(start, -VideoShots.Handle)) * 0.2
		local radius = 16 + (index - 1) * 1.2
		local height = 5 + (index - 1) * 1.3
		return pad + Vector3.new(math.cos(angle) * radius, height, math.sin(angle) * radius), pad + Vector3.new(0, 4 + (index - 1) * 1.4, 0)
	elseif n == 5 then
		-- low by the tower's foot, tilting up its whole height as it erupts
		local pad = at.Pads[shot.Building]
		local toIce = Vector3.new(-pad.X, 0, -pad.Z).Unit
		local side = toIce:Cross(Vector3.yAxis)
		-- (diagonally out, beside the ice's stage, far enough to take in the tower's whole height)
		local position = pad + toIce * 18 - side * 22 + Vector3.new(0, 3, 0)
		local tilt = VideoShots.Ease(t, 1.1, 2.6)
		return position, pad + Vector3.new(0, 8 + 44 * tilt, 0)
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
	end
	return nil, nil
end

return VideoShots
