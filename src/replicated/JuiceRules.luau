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

return JuiceRules
