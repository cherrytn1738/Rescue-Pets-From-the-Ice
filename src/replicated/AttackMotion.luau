--[[
AttackMotion: the motion maths of the building attacks, all eight of which hit with weight (AttackConfig.Timings: the
Wrecking Crane's Swing and the Flamethrower Turret's Stream, the pilot; Peck, Glow, Chisel, Drill, Arc and Beam, the
rollout; each kind's own timeline below, Timeline(kind, m, strikes) any of them), as pure functions. Used by AttackRules (strike times, lengths),
BuildingAttacks (client: the poses) and tests/BuildingAttacks.spec.luau. No Instances, no clock: numbers and vectors in,
numbers and vectors out.

Curves (s from 0 to 1; each starts at 0 and ends at 1 unless it says otherwise):
  In(s, power)                 starts slow, ends fast (a heavy thing accelerating into its hit)
  Out(s, power)                starts fast, ends slow
  InOut(s, power)              slow, fast, slow (a wind-up)
  Settle(s, bounces, decay)    0 to 1, overshooting and swinging back `bounces` half-swings, each smaller (decay: how fast
                               they die away); ends exactly at 1
  Wobble(s, bounces, decay)    1 to 0 the same way: a kick that swings past rest and settles (ends exactly at 0)

The crane (a real pendulum on a rigid cable; AttackConfig.Timings.Swing): CraneTimes(m) when each phase starts (seconds
at speed 1): Top (the wind-up's top), Drop (the drop starts: the whoosh), Contact (the ball meets the face: the strike),
Free (the hit-stop ends), Out (the rebound's furthest point), Rest (the ball hangs still again), SlewOut (the boom starts
back), SlewHome (the boom at rest), End. PendulumAngle(m, t, back, contact) the cable's angle (radians, + towards the
face; back: the wind-up's angle, contact: the angle at which the ball meets the face); SlewAngle(m, t, slewTo) the boom's
turn (radians); ChainSway(m, state, t, angleAt) the chain's two bends, a damped spring each, pushed by the pendulum's
changes of speed (state carried from frame to frame).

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

function AttackMotion.CraneTimes(m)
	local times = {}
	times.Top = m.WindUp
	times.Drop = times.Top + m.Hang
	times.Contact = times.Drop + m.Drop
	times.Free = times.Contact + m.HitStop
	times.Out = times.Free + m.Recoil
	times.Rest = times.Out + m.Settle
	times.SlewOut = times.Free + m.SlewDelay
	times.SlewHome = times.SlewOut + m.SlewBack
	times.End = math.max(times.Rest, times.SlewHome)
	return times
end

-- 1 to 0, still at both ends (a swing dying away without a jolt): (1 - s)^decay (1 + decay s).
local function dying(s: number, decay: number): number
	s = clamp01(s)
	return (1 - s) ^ decay * (1 + decay * s)
end

-- The cable's angle at t (radians; + swings the ball towards the face): pulled back to -back over the wind-up (InOut),
-- a breath at the top, the drop (a pendulum's quarter swing: still at the top, fastest as it meets the face at
-- `contact`), frozen for the hit-stop, the rebound off the face to -back x Bounce (fastest as it leaves, still at the
-- far end), then swinging to and fro, dying away to rest.
function AttackMotion.PendulumAngle(m, t: number, back: number, contact: number): number
	local times = AttackMotion.CraneTimes(m)
	local bounce = back * m.Bounce
	if t <= times.Top then
		return -back * AttackMotion.InOut(t / math.max(m.WindUp, 1e-3), m.WindPower)
	elseif t <= times.Drop then
		return -back
	elseif t <= times.Contact then
		local s = (t - times.Drop) / math.max(m.Drop, 1e-3)
		return contact - (back + contact) * math.cos(math.pi / 2 * s)
	elseif t <= times.Free then
		return contact
	elseif t <= times.Out then
		local s = (t - times.Free) / math.max(m.Recoil, 1e-3)
		return contact - (contact + bounce) * math.sin(math.pi / 2 * s)
	elseif t < times.Rest then
		local s = (t - times.Out) / math.max(m.Settle, 1e-3)
		return -bounce * dying(s, m.SettleDecay) * math.cos(math.pi * m.SettleSwings * s)
	end
	return 0
end

-- The boom's turn at t (radians): to face the strike (InOut), held through the hit, back past rest and settling.
function AttackMotion.SlewAngle(m, t: number, slewTo: number): number
	local times = AttackMotion.CraneTimes(m)
	if t < m.Slew then
		return slewTo * AttackMotion.InOut(t / math.max(m.Slew, 1e-3), m.SlewPower)
	elseif t < times.SlewOut then
		return slewTo
	elseif t < times.SlewHome then
		return slewTo * (1 - AttackMotion.Settle((t - times.SlewOut) / math.max(m.SlewBack, 1e-3), m.SlewBounces, m.SlewDecay))
	end
	return 0
end

-- The chain's sway (tiers 2-5): its first two bends along it (sin(pi s) and sin(2 pi s), s from its top to the ball),
-- each a damped spring (ChainFreq Hz, the second 2.3 times faster; ChainDamping) pushed the other way by every change of
-- the pendulum's speed (ChainSway): it trails as the ball sets off and whips on when the ball stops against the face.
-- state = { t, w, y1, v1, y2, v2 } (start it at {}), stepped in 1/240 s to t (angleAt(t): the cable's angle then);
-- returns the two bends (radians: each x the chain's length is its middle's offset, at most ChainMax).
local CHAIN_STEP = 1 / 240
function AttackMotion.ChainSway(m, state, t: number, angleAt: (number) -> number): (number, number)
	if state.t == nil or t < state.t then
		state.t, state.w, state.y1, state.v1, state.y2, state.v2 = 0, 0, 0, 0, 0, 0 -- (a clock set back: from the start)
	end
	local w1 = 2 * math.pi * m.ChainFreq
	local w2 = w1 * 2.3
	local zeta = m.ChainDamping
	local steps = 0
	while state.t + CHAIN_STEP <= t and steps < 2400 do
		steps += 1
		local t1 = state.t + CHAIN_STEP
		local w = (angleAt(t1) - angleAt(state.t)) / CHAIN_STEP
		local kick = (w - state.w) * m.ChainSway
		state.v1 += (-w1 * w1 * state.y1 - 2 * zeta * w1 * state.v1) * CHAIN_STEP - kick
		state.y1 += state.v1 * CHAIN_STEP
		state.v2 += (-w2 * w2 * state.y2 - 2 * zeta * w2 * state.v2) * CHAIN_STEP - kick * 0.35
		state.y2 += state.v2 * CHAIN_STEP
		state.w, state.t = w, t1
	end
	local limit = m.ChainMax
	return math.clamp(state.y1, -limit, limit), math.clamp(state.y2, -limit * 0.4, limit * 0.4)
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

-- The other six (the rollout: AttackConfig.Timings.Peck, .Glow, .Chisel, .Drill, .Arc, .Beam) ------------------------------
-- Each timeline: Contact (the first strike), Free (its hit-stop ends), Strikes (each strike's time), End; and each kind's
-- own phases (below). Every one: a wind-up, a fast strike, a hit-stop at contact, a recoil that overshoots and settles.

-- 0 at both ends: a kick that rises at once, swings past rest `bounces` half-swings and dies away (a recoil from rest).
function AttackMotion.Rebound(s: number, bounces: number, decay: number): number
	s = clamp01(s)
	return math.sin(math.pi * bounces * s) * (1 - s) ^ decay
end

-- The Ice Pick Post: Top (wound back), Snap (the spring arm shoots out), Contact, Free, Home (the arm folded again), End
-- (the pick settled).
function AttackMotion.PeckTimes(m)
	local times = {}
	times.Top = m.WindUp
	times.Snap = times.Top + m.Hang
	times.Contact = times.Snap + m.Snap
	times.Free = times.Contact + m.HitStop
	times.Home = times.Free + m.Recoil
	times.End = times.Home + m.Settle
	times.Strikes = { times.Contact }
	return times
end

-- The Heat Lamp: Aimed, Pulse (the heat leaves the lamp), Contact, Free, Fade (the cone starts to fade), End.
function AttackMotion.GlowTimes(m)
	local times = {}
	times.Aimed = m.Aim
	times.Pulse = times.Aimed + m.Heat
	times.Contact = times.Pulse + m.Travel
	times.Free = times.Contact + m.HitStop
	times.Fade = times.Free + m.Hold
	times.End = times.Fade + math.max(m.Fade, m.Return)
	times.Strikes = { times.Contact }
	return times
end

-- The Chisel Mill: Launches (each chisel leaves the wheel), Strikes (each stabs the face), Pops (each pops out), SpinEnd
-- (the wheel at rest again), End (the last chisel has fallen).
function AttackMotion.ChiselTimes(m, strikes: number)
	local times = { Launches = {}, Strikes = {}, Pops = {} }
	for index = 1, strikes do
		local at = m.SpinUp + m.Gap * (index - 1)
		times.Launches[index] = at
		times.Strikes[index] = at + m.Flight
		times.Pops[index] = at + m.Flight + m.HitStop + m.Stick
	end
	times.Contact = times.Strikes[1]
	times.Free = times.Contact + m.HitStop
	times.SpinEnd = times.Launches[strikes] + m.SpinDown
	times.End = math.max(times.Pops[strikes] + m.Fall, times.SpinEnd)
	return times
end

-- The Ice Drill: Plunge (the bit feeds into the ground), Race (the crack runs to the block), Erupt (the bit bursts up
-- under it), Contact, Free, Sink (it goes down again), Hidden (gone), End (risen back out at the station and settled).
function AttackMotion.DrillTimes(m, strikes: number)
	local times = { Strikes = {} }
	times.Plunge = m.SpinUp
	times.Race = times.Plunge + m.Plunge
	times.Erupt = times.Race + m.Race
	times.Contact = times.Erupt + m.Erupt
	times.Free = times.Contact + m.HitStop
	for index = 1, strikes do
		times.Strikes[index] = if index == 1 then times.Contact else times.Free + m.Grind * (index - 1) / strikes
	end
	times.Sink = times.Free + m.Grind
	times.Hidden = times.Sink + m.Sink
	times.End = times.Hidden + m.Rise
	return times
end

-- The Lava Pump: Top (heaved back), Stroke (the pump's stroke starts), Launch (the blob leaves the nozzle), Contact,
-- Free, Rest (the pump settled), End (the splash gone and the pump at rest).
function AttackMotion.ArcTimes(m)
	local times = {}
	times.Top = m.WindUp
	times.Stroke = times.Top + m.Hang
	times.Launch = times.Stroke + m.Stroke
	times.Contact = times.Launch + m.Flight
	times.Free = times.Contact + m.HitStop
	times.Rest = times.Launch + m.Settle
	times.End = math.max(times.Free + m.Splash, times.Rest)
	times.Strikes = { times.Contact }
	return times
end

-- The Sun Mirror Tower: Tilted (to the sun), Snap (it snaps to the block), Contact (the beam on the block), Free, Cut (the
-- beam stops), End (the mirror at rest).
function AttackMotion.BeamTimes(m, strikes: number)
	local times = { Strikes = {} }
	times.Tilted = m.Tilt
	times.Snap = times.Tilted + m.Charge
	times.Contact = times.Snap + m.Snap
	times.Free = times.Contact + m.HitStop
	for index = 1, strikes do
		times.Strikes[index] = if index == 1 then times.Contact else times.Free + m.Burn * (index - 1) / strikes
	end
	times.Cut = times.Free + m.Burn
	times.End = times.Cut + math.max(m.Cut, m.Return)
	return times
end

-- Any kind's timeline (the pilot's too): its strikes, its End, and Whoosh: when its whoosh plays, the start of the move
-- that carries the strike (the crane's drop, the turret's shot, the pick's snap, the lamp's heat rising, the first
-- chisel leaving the wheel, the drill's plunge, the lava's launch, the mirror's charge), so it leads into the impact.
local function timeline(kind: string, m, strikes: number)
	if kind == "Swing" then
		local times = AttackMotion.CraneTimes(m)
		times.Strikes = { times.Contact }
		times.Whoosh = times.Drop
		return times
	elseif kind == "Stream" then
		local times = AttackMotion.StreamTimes(m, strikes)
		times.Whoosh = times.Fire
		return times
	elseif kind == "Peck" then
		local times = AttackMotion.PeckTimes(m)
		times.Whoosh = times.Snap
		return times
	elseif kind == "Glow" then
		local times = AttackMotion.GlowTimes(m)
		times.Whoosh = times.Aimed
		return times
	elseif kind == "Chisel" then
		local times = AttackMotion.ChiselTimes(m, strikes)
		times.Whoosh = times.Launches[1]
		return times
	elseif kind == "Drill" then
		local times = AttackMotion.DrillTimes(m, strikes)
		times.Whoosh = times.Plunge
		return times
	elseif kind == "Arc" then
		local times = AttackMotion.ArcTimes(m)
		times.Whoosh = times.Launch
		return times
	end
	local times = AttackMotion.BeamTimes(m, strikes)
	times.Whoosh = times.Tilted
	return times
end
AttackMotion.Timeline = timeline

-- The pick's spring arm, a lazy-tongs: `cells` crossed pairs of rigid bars `bar` long pinned at their middles and ends,
-- with half bars to a pin at each end. At a length (pin to pin) it returns each cell's length along the arm and how far
-- the bars' outer pins stand off its line. Every bar keeps its length at any length; past (cells + 1) x bar it can't
-- reach (it stays straight).
function AttackMotion.Tongs(length: number, cells: number, bar: number): (number, number)
	local cell = math.min(length / (cells + 1), bar)
	return cell, math.sqrt(math.max(bar * bar - cell * cell, 0)) / 2
end

-- The bar length that lets the arm fold to `fold` degrees from its line and open to `open` degrees reaching `reach` more.
function AttackMotion.TongsBar(reach: number, cells: number, open: number, fold: number): number
	return reach / ((cells + 1) * (math.cos(math.rad(open)) - math.cos(math.rad(fold))))
end

-- A thrown thing's path: from a to b, Apex studs above the straight line at its middle (a parabola under gravity).
function AttackMotion.Lob(a: Vector3, b: Vector3, apex: number, s: number): Vector3
	return a:Lerp(b, s) + Vector3.yAxis * (4 * apex * s * (1 - s))
end

-- Its direction of travel at s (not unit).
function AttackMotion.LobVelocity(a: Vector3, b: Vector3, apex: number, s: number): Vector3
	return (b - a) + Vector3.yAxis * (4 * apex * (1 - 2 * s))
end

return AttackMotion
