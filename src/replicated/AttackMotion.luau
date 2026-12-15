--[[
AttackMotion: the motion maths of the building attacks that hit with weight (the Wrecking Crane and the Flamethrower
Turret so far: AttackConfig.Timings.Swing and .Stream), as pure functions. Used by AttackRules (strike times, lengths),
BuildingAttacks (client: the poses) and tests/BuildingAttacks.spec.luau. No Instances, no clock: numbers and vectors in,
numbers and vectors out.

Curves (s from 0 to 1; each starts at 0 and ends at 1 unless it says otherwise):
  In(s, power)                 starts slow, ends fast (a heavy thing accelerating into its hit)
  Out(s, power)                starts fast, ends slow
  InOut(s, power)              slow, fast, slow (a wind-up)
  Settle(s, bounces, decay)    0 to 1, overshooting and swinging back `bounces` half-swings, each smaller (decay: how fast
                               they die away); ends exactly at 1
  Wobble(s, bounces, decay)    1 to 0 the same way: a kick that swings past rest and settles (ends exactly at 0)

The crane: SwingTimes(m) when each phase of a swing starts (seconds at speed 1): Top (the wind-up's top), Drop (the drop
starts: the whoosh), Release (the cable lets go), Contact (the ball hits: the strike), Free (the hit-stop ends), Landed (the
bounce reaches the snow), Gone (sunk), SlewHome (the boom back at rest), End; SwingAngle(m, t, backDegrees) the
pendulum's angle before the release (radians, negative = pulled back: backDegrees, the room behind the ball, times
m.WindRoom); BounceGravity(fromY, upSpeed, landY, seconds) the gravity that lands a bounce at landY exactly `seconds`
later; Ballistic(from, to, seconds, gravity) the velocity that carries a body from `from` to `to` in `seconds` under
`gravity` (studs/s² down), At(from, velocity, gravity, t) where it is t seconds later; Bounce(normal, out, up) the
velocity off a face.

The turret: StreamTimes(m, strikes): Fire (the stream leaves the nozzle: the whoosh and the recoil), Contact (it splashes
on the block: the first strike), Strikes (each strike's time), Launches (when each strike's fire left the nozzle: Travel
earlier), Cut (the stream stops), End.
]]
local AttackMotion = {}

local function clamp01(s: number): number
	return math.clamp(s, 0, 1)
end

function AttackMotion.In(s: number, power: number): number
	return clamp01(s) ^ power
end

function AttackMotion.Out(s: number, power: number): number
	return 1 - (1 - clamp01(s)) ^ power
end

function AttackMotion.InOut(s: number, power: number): number
	s = clamp01(s)
	if s < 0.5 then
		return 0.5 * (2 * s) ^ power
	end
	return 1 - 0.5 * (2 - 2 * s) ^ power
end

function AttackMotion.Settle(s: number, bounces: number, decay: number): number
	s = clamp01(s)
	return 1 - (1 - s) ^ decay * math.cos(math.pi * bounces * s)
end

function AttackMotion.Wobble(s: number, bounces: number, decay: number): number
	s = clamp01(s)
	return (1 - s) ^ decay * math.cos(math.pi * bounces * s)
end

-- The crane -------------------------------------------------------------------------------------------------------------

function AttackMotion.SwingTimes(m)
	local times = {}
	times.Top = m.WindUp
	times.Drop = times.Top + m.Hang
	times.Release = times.Drop + m.Swing
	times.Contact = times.Release + m.Fly
	times.Free = times.Contact + m.HitStop
	times.Landed = times.Free + m.Recoil
	times.Gone = times.Landed + m.Sink
	times.SlewHome = times.Free + m.SlewBack
	times.End = math.max(times.Gone + m.Reload, times.SlewHome)
	return times
end

-- The pendulum's angle (radians; negative: pulled back, away from the block) from the start to the release: pulled back
-- m.WindRoom of backDegrees (the room behind the ball) over the wind-up.
function AttackMotion.SwingAngle(m, t: number, backDegrees: number): number
	local times = AttackMotion.SwingTimes(m)
	local back = -math.rad(backDegrees * m.WindRoom)
	if t <= times.Top then
		return back * AttackMotion.InOut(t / math.max(m.WindUp, 1e-3), m.WindPower)
	elseif t <= times.Drop then
		return back
	end
	local release = math.rad(m.ReleaseAngle)
	return back + (release - back) * AttackMotion.In((t - times.Drop) / math.max(m.Swing, 1e-3), m.SwingPower)
end

-- The gravity (studs/s², down) under which a body leaving fromY at upSpeed (studs/s, up) is at landY `seconds` later; at
-- least minimum (a landing higher than it can reach falls a little short instead).
function AttackMotion.BounceGravity(fromY: number, upSpeed: number, landY: number, seconds: number, minimum: number?): number
	seconds = math.max(seconds, 1e-3)
	return math.max(2 * (fromY - landY + upSpeed * seconds) / (seconds * seconds), minimum or 30)
end

function AttackMotion.Ballistic(from: Vector3, to: Vector3, seconds: number, gravity: number): Vector3
	seconds = math.max(seconds, 1e-3)
	return (to - from) / seconds + Vector3.new(0, 0.5 * gravity * seconds, 0)
end

function AttackMotion.At(from: Vector3, velocity: Vector3, gravity: number, t: number): Vector3
	return from + velocity * t - Vector3.new(0, 0.5 * gravity * t * t, 0)
end

-- Off a face with this outward normal: `out` studs/s straight out of it, `up` studs/s up.
function AttackMotion.Bounce(normal: Vector3, out: number, up: number): Vector3
	return normal * out + Vector3.new(0, up, 0)
end

-- The turret ------------------------------------------------------------------------------------------------------------

function AttackMotion.StreamTimes(m, strikes: number)
	local times = {}
	times.Fire = m.Aim + m.Charge
	times.Contact = times.Fire + m.Travel
	times.Strikes = { times.Contact }
	times.Launches = { times.Fire }
	for index = 2, strikes do
		local at = times.Contact + m.HitStop + m.Blast * (index - 1) / math.max(strikes - 1, 1)
		times.Strikes[index] = at
		times.Launches[index] = math.max(times.Fire, at - m.Travel)
	end
	times.Cut = times.Contact + m.HitStop + m.Blast
	times.End = times.Cut + math.max(m.Cut, m.Return)
	return times
end

return AttackMotion
