--[[
JuiceRules (pure, shared): the rules behind the effects while you tap (client Juice; settings SwingConfig.Juice;
docs/GAME_DESIGN.md "Juice"; spec tests/Juice.spec.luau). Everything grows with the Rhythm Streak's heat:
 * JuiceRules.Heat(step, steps) -> 0..1          0 before the streak and at its first note, 1 at the top note
 * JuiceRules.Colour(heat, juice) -> Color3       Cold (the first note's blue) to Warm (the top note's gold)
 * JuiceRules.Scale(base, heat, juice) -> number  base x (1 + Grow x heat): bigger at the top
 * JuiceRules.Count(base, heat, juice, reduced?, reducedCount?) -> integer   how many of something: grows like Scale,
                                                  rounded; with reduced effects reducedCount (default 0)
 * JuiceRules.Merge(flying, wanted, max) -> (new, merged)   of `wanted` crystal shards with `flying` already in the air:
                                                  how many fly as new ones (never past max) and how many merge into
                                                  shards already flying
 * JuiceRules.Arc(from, to, arc, t) -> Vector2    a point on the shard's flight: a curve from `from` to `to` bowed up
                                                  by arc x the distance (t 0..1)
 * JuiceRules.EdgeGlow(on, heat, flare, glow) -> transparency   the edge glow at its edge: none (1) without a streak,
                                                  Faint at the first note to Full at the top; `flare` (0..1, the
                                                  Crescendo's) takes it towards Flare
 * JuiceRules.BarTrail(trail, share, hanging, dt, bar) -> number   the HP bar's white chunk: where its end is (a share
                                                  of the bar) the next frame: never below the fill (`share`), never
                                                  more than MaxLag above it, still while `hanging`, then draining to
                                                  the fill over about Drain seconds
 * JuiceRules.Struggle(gone, creature) -> 0..1    how hard the creature in the ice struggles with `gone` of the block's
                                                  HP gone: 0 until From, then rising to 1 at the end
 * JuiceRules.Shards(weight, heat, heavy, shards) -> integer   ice shards towards the camera from one hit: more with the
                                                  tool's weight, the streak's heat and a heavy hit; none on a light one
The rainbow (the damage numbers, the stars, the ripple, the trail, the hit counter) and the click's extras:
 * JuiceRules.Rainbow(position, colours) -> Color3   round the rainbow (in colours; blended in between, wrapping round)
 * JuiceRules.HueStep(rate, rainbow) -> number    how far the next hit moves round it: more at higher tap rates
 * JuiceRules.TapRate(times, now, window) -> number   taps a second over the last `window` seconds
 * JuiceRules.NumberColour(hue, t, rainbow) -> Color3   a number's colour, drifting on as it floats up
 * JuiceRules.StarCount(heat, juice, reduced, phone), JuiceRules.PopCount(juice, reduced, phone) -> integer
 * JuiceRules.Bounce(from, velocity, gravity, floorY, keep, age) -> Vector2   a popped crystal: up, down, one bounce
 * JuiceRules.TrailPoints(from, to, spacing, carry, most) -> (points, carry)   the trail's sparkles along a move
 * JuiceRules.CounterColour(hits, juice) -> Color3   the hit counter: white, turning rainbow as it grows
]]
local JuiceRules = {}

function JuiceRules.Heat(step: number?, steps: number): number
	if type(step) ~= "number" or step < 1 or steps <= 1 then
		return 0
	end
	return math.clamp((step - 1) / (steps - 1), 0, 1)
end

function JuiceRules.Colour(heat: number, juice): Color3
	return juice.Cold:Lerp(juice.Warm, math.clamp(heat, 0, 1))
end

function JuiceRules.Scale(base: number, heat: number, juice): number
	return base * (1 + juice.Grow * math.clamp(heat, 0, 1))
end

function JuiceRules.Count(base: number, heat: number, juice, reduced: boolean?, reducedCount: number?): number
	if reduced then
		return reducedCount or 0
	end
	return math.max(0, math.floor(JuiceRules.Scale(base, heat, juice) + 0.5))
end

function JuiceRules.Merge(flying: number, wanted: number, max: number): (number, number)
	local new = math.clamp(max - flying, 0, wanted)
	return new, wanted - new
end

function JuiceRules.Arc(from: Vector2, to: Vector2, arc: number, t: number): Vector2
	local middle = (from + to) / 2 - Vector2.new(0, (to - from).Magnitude * arc)
	local u = 1 - t
	return from * (u * u) + middle * (2 * u * t) + to * (t * t)
end

function JuiceRules.EdgeGlow(on: boolean, heat: number, flare: number, glow): number
	local base = if on then glow.Faint + (glow.Full - glow.Faint) * math.clamp(heat, 0, 1) else 1
	return base + (glow.Flare - base) * math.clamp(flare, 0, 1)
end

function JuiceRules.BarTrail(trail: number?, share: number, hanging: boolean, dt: number, bar): number
	if not trail or trail < share then
		return share -- (a new block, or the HP went up: no chunk)
	end
	if not hanging then
		trail += (share - trail) * math.min(1, dt * 3 / math.max(bar.Drain, 1e-3))
		if trail - share < 1e-3 then
			trail = share
		end
	end
	return math.min(trail, share + bar.MaxLag)
end

function JuiceRules.Struggle(gone: number, creature): number
	local from = math.clamp(creature.From, 0, 0.99)
	local t = math.clamp((gone - from) / (1 - from), 0, 1)
	return t ^ creature.Power
end

function JuiceRules.Shards(weight: number, heat: number, heavy: boolean, shards): number
	local count = shards.PerWeight * math.max(weight, 0) + shards.PerHeat * math.clamp(heat, 0, 1) + (if heavy then shards.Heavy else 0)
	return math.clamp(math.floor(count + 0.5), 0, shards.Max)
end

-- What a phone draws (the touch layout): the sprite cap and the shards a hit, lighter than a PC's.
function JuiceRules.SpriteCap(juice, phone: boolean): number
	return math.max(1, math.floor(if phone then math.min(juice.Phone.Sprites, juice.Sprites) else juice.Sprites))
end

function JuiceRules.PhoneShards(count: number, juice, phone: boolean): number
	return if phone then math.floor(count * math.clamp(juice.Phone.Shards, 0, 1) + 0.5) else count
end

-- The rainbow (SwingConfig.Juice.Rainbow) --------------------------------------------------------------------------

-- The colour at `position` round the rainbow, in colours: 0 is the first of `colours`, 1 the second, ... and past the
-- last it comes round to the first again; in between, the two blended.
function JuiceRules.Rainbow(position: number, colours: { Color3 }): Color3
	local count = #colours
	local p = position % count
	local index = math.floor(p)
	return colours[index + 1]:Lerp(colours[(index + 1) % count + 1], p - index)
end

-- How far round the rainbow the next hit moves: Step colours at SlowRate taps a second or slower, easing up to
-- FastStep at FastRate and faster.
function JuiceRules.HueStep(rate: number, rainbow): number
	local span = math.max(rainbow.FastRate - rainbow.SlowRate, 1e-3)
	local t = math.clamp((rate - rainbow.SlowRate) / span, 0, 1)
	return rainbow.Step + (rainbow.FastStep - rainbow.Step) * t
end

-- Taps a second: the click times within the last `window` seconds before `now`.
function JuiceRules.TapRate(times: { number }, now: number, window: number): number
	local count = 0
	for _, at in times do
		if now - at <= window and at <= now then
			count += 1
		end
	end
	return count / math.max(window, 1e-3)
end

-- A damage number's colour: its hue drifting Drift colours on over its life (t 0..1).
function JuiceRules.NumberColour(hue: number, t: number, rainbow): Color3
	return JuiceRules.Rainbow(hue + rainbow.Drift * math.clamp(t, 0, 1), rainbow.Colours)
end

-- The star burst's stars at the click: none with reduced effects; Count (a phone: at most Phone.Stars), and Extra
-- more at the top note.
function JuiceRules.StarCount(heat: number, juice, reduced: boolean, phone: boolean): number
	if reduced then
		return 0
	end
	local stars = juice.Stars
	local base = if phone then math.min(juice.Phone.Stars, stars.Count) else stars.Count
	return math.max(0, math.floor(base + stars.Extra * math.clamp(heat, 0, 1) + 0.5))
end

-- The crystal pops at the click: Count (a phone: at most Phone.Pops); one with reduced effects.
-- `roll` (0 to 1, a random number; left out: the most) picks how many of them this click: one to the most.
function JuiceRules.PopCount(juice, reduced: boolean, phone: boolean, roll: number?): number
	local most = if phone then math.min(juice.Phone.Pops, juice.Pops.Count) else juice.Pops.Count
	most = math.max(0, math.floor(if reduced then math.min(most, 1) else most))
	if roll and most > 1 then
		return 1 + math.min(math.floor(math.clamp(roll, 0, 1) * most), most - 1)
	end
	return most
end

-- Where a popped crystal is `age` seconds after it left `from` at `velocity` (px/s; screen y down) under `gravity`
-- (px/s^2, down): it falls to the floor (y = floorY, at or below `from`), bounces once keeping `keep` of its speed,
-- and rests on the floor after its second landing.
function JuiceRules.Bounce(from: Vector2, velocity: Vector2, gravity: number, floorY: number, keep: number, age: number): Vector2
	local g = math.max(gravity, 1e-3)
	local drop = math.max(floorY - from.Y, 0)
	local landing = (velocity.Y + math.sqrt(velocity.Y * velocity.Y + 2 * g * drop)) / g -- (when it first reaches the floor)
	if age <= landing then
		return Vector2.new(from.X + velocity.X * age, math.min(floorY, from.Y + velocity.Y * age + 0.5 * g * age * age))
	end
	local x = from.X + velocity.X * landing
	local up = -keep * (velocity.Y + g * landing) -- (straight back up, slower)
	local since = age - landing
	local y = floorY + up * since + 0.5 * g * since * since
	return Vector2.new(x + velocity.X * keep * since, math.min(y, floorY))
end

-- The trail: points every `spacing` px along the pointer's move from `from` to `to`, starting `carry` px past the
-- last point, at most `most`; returns the points and the new carry.
function JuiceRules.TrailPoints(from: Vector2, to: Vector2, spacing: number, carry: number, most: number): ({ Vector2 }, number)
	local points = {}
	local distance = (to - from).Magnitude
	spacing = math.max(spacing, 1)
	if distance <= 0 then
		return points, carry
	end
	local direction = (to - from) / distance
	local along = spacing - carry
	while along <= distance and #points < most do
		table.insert(points, from + direction * along)
		along += spacing
	end
	return points, if #points >= most then 0 else distance - (along - spacing)
end

-- The hit counter's colour: white until From hits, turning to the rainbow (HueStep colours on a hit) by Full hits.
function JuiceRules.CounterColour(hits: number, juice): Color3
	local counter = juice.Counter
	local share = math.clamp((hits - counter.From) / math.max(counter.Full - counter.From, 1), 0, 1)
	return Color3.new(1, 1, 1):Lerp(JuiceRules.Rainbow(hits * counter.HueStep, juice.Rainbow.Colours), share)
end

-- 16. Falling damage numbers. Where a number is `age` seconds after it popped in, from where it popped in (px, screen
-- y down): it hangs `hang` seconds, then leaves at `kick` px/s up and `drift` px/s sideways and falls under `gravity`.
function JuiceRules.FallOffset(age: number, kick: number, drift: number, gravity: number, hang: number): Vector2
	local t = math.max(0, age - math.max(hang, 0))
	return Vector2.new(drift * t, -kick * t + 0.5 * gravity * t * t)
end

-- How faded a falling number is (0 = solid) at `t`, the share of its time gone: solid until `fadeFrom`, then out.
function JuiceRules.FallFade(t: number, fadeFrom: number): number
	if t <= fadeFrom then
		return 0
	end
	return math.clamp((t - fadeFrom) / math.max(1 - fadeFrom, 1e-3), 0, 1)
end

-- Its starting tilt in degrees: `roll` (0 to 1) picks within TiltMin..TiltMax, `side` (-1 or 1) the way.
function JuiceRules.FallTilt(roll: number, side: number, juice): number
	local F = juice.Fall
	local low, high = math.min(F.TiltMin, F.TiltMax), math.max(F.TiltMin, F.TiltMax)
	return (if side < 0 then -1 else 1) * (low + (high - low) * math.clamp(roll, 0, 1))
end

-- How many may be on screen at once (fewer on a phone).
function JuiceRules.FallCap(juice, phone: boolean): number
	local most = juice.Fall.Max
	if phone then
		most = math.min(most, juice.Phone.Numbers)
	end
	return math.max(1, math.floor(most))
end

return JuiceRules
