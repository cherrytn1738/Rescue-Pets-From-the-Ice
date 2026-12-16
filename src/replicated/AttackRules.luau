--[[
AttackRules: the building attacks' rules as pure functions (AttackConfig; docs/GAME_DESIGN.md, "How each building
attacks"), used by BuildingAttacks (client) and tests/BuildingAttacks.spec.luau.

  Interval(spec, owned)            seconds between a building's attacks: Interval[1] with 1 copy, faster with more (a log
                                   scale) down to Interval[2] at Rules.SpeedCap copies.
  Speed(spec, owned)               how much faster its animation plays (1 with one copy, at most Rules.MaxSpeed).
  Duration(kind, strikes)          an attack's length at speed 1, seconds (its kind's timeline: AttackMotion.Timeline).
  StrikeTimes(kind, strikes)       when each of its strikes lands, seconds from its start (speed 1).
  Mode(isOwnPlot, distance, reduced)  "Full" (your plot), "Reduced" (your plot with reduced effects: the motion, a
                                   flash and a few marks, no particles), "Simple" (another plot within OtherDistance:
                                   the motion and a flash) or nil (none).
  Scale(tier, faded, soft)         the attack's size: its tier's TierScale, smaller when faded or soft.
  Db(spec, tier, options)          a strike's level in dB (options: Repeat, Faded, Soft, Other, Ducked, Crescendo, Fence).
  Level(db)                        the Sound.Volume of a level (dB from the swing's Reference); 0 for nil.
  RollOff(isOwnPlot, whoosh)       the 3D roll-off for a building sound: { Min, Max, Mode } (Rules.Sound.RollOff).
  Audible(isOwnPlot, whoosh, distance)  whether a 3D building sound that far from the camera can be heard at all.
  Volume(db, distance, isOwnPlot)  the Sound.Volume for that level at that distance from the camera (0: silent), as a
                                   2D sound fading by hand (the 3D sounds use Level and RollOff instead).
  NewSoundGate() -> gate; gate:Take(now, key, isOwnPlot, lead) -> boolean   the caps on building sounds at once (a
                                   whoosh, lead, never takes the last place: it is kept for an impact; unless that
                                   building's last whoosh was over Sound.LeadStarve seconds ago).
  MarkCap(mode)                    how many marks a block keeps at once.
  JoltAllowed(mode, soft, faded, sinceOwnTap)   whether a heavy hit pushes the block.
  PickFace(blockCFrame, size, from, camera, faces, height, lateral, avoid) -> (point, normal, top)  where an attack from
                                   `from` lands: the face it can reach (its normal towards the attacker) that the camera
                                   sees best, `height` up it (a share), `lateral` (-1..1) across it towards the attacker;
                                   never the face towards `avoid` (a world direction from the block: where you stand and
                                   tap) unless no other can be reached.
  SoundSpeed(spec, tier)           the playback speed of a building's sound at a tier (TierSpeed, or TunedSpeed); a
                                   heavy one's (Thump) lower: HeavySpeed, or a Tuned one an octave down.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AttackConfig = require(ReplicatedStorage.AttackConfig)
local AttackMotion = require(ReplicatedStorage.AttackMotion)

local AttackRules = {}
local RULES = AttackConfig.Rules
local REFERENCE = 0.63 -- (AudioConfig.Swing.Reference: the Sound.Volume of 0 dB, so the levels sit with the swing's)

function AttackRules.Interval(spec, owned: number): number
	local slow, fast = spec.Interval[1], spec.Interval[2]
	local t = math.clamp(math.log(math.max(1, owned)) / math.log(RULES.SpeedCap), 0, 1)
	return slow + (fast - slow) * t
end

function AttackRules.Speed(spec, owned: number): number
	return math.clamp(spec.Interval[1] / AttackRules.Interval(spec, owned), 1, RULES.MaxSpeed)
end

function AttackRules.StrikeTimes(kind: string, strikes: number): { number }
	return AttackMotion.Timeline(kind, AttackConfig.Timings[kind], strikes).Strikes
end

function AttackRules.Duration(kind: string, strikes: number): number
	return AttackMotion.Timeline(kind, AttackConfig.Timings[kind], strikes).End
end

function AttackRules.Mode(isOwnPlot: boolean, distance: number, reduced: boolean): string?
	if isOwnPlot then
		return if reduced then "Reduced" else "Full"
	end
	if distance <= RULES.OtherDistance then
		return "Simple"
	end
	return nil
end

function AttackRules.Scale(tier: number, faded: boolean?, soft: boolean?): number
	local scale = AttackConfig.TierScale[math.clamp(tier, 1, 5)]
	if faded then
		scale *= RULES.Faded.Scale
	end
	if soft then
		scale *= RULES.Soft.Scale
	end
	return scale
end

-- options: Repeat (a later strike of the same attack), Faded, Soft, Other (another player's plot), Ducked (just after your
-- own tap), Fence (a fence post's peck). A higher tier sounds a little fuller (+0.5 dB a tier).
function AttackRules.Db(spec, tier: number, options): number?
	options = options or {}
	local db
	if options.Fence then
		db = RULES.Fence.Db
	elseif options.Repeat then
		db = spec.RepeatDb
		if db == nil then
			return nil
		end
	else
		db = spec.Db
	end
	db += RULES.Sound.TierDb * (math.clamp(tier, 1, 5) - 1)
	if options.Faded then
		db += RULES.Faded.Db
	end
	if options.Soft then
		db += RULES.Soft.Db
	end
	if options.Other then
		db += RULES.Sound.OtherDb
	end
	if options.Ducked then
		db += RULES.Sound.DuckDb
	end
	if options.Crescendo then
		db += RULES.Sound.CrescendoDuck.Db
	end
	return db
end

function AttackRules.Level(db: number?): number
	return if db == nil then 0 else REFERENCE * 10 ^ (db / 20)
end

function AttackRules.RollOff(isOwnPlot: boolean, whoosh: boolean?)
	local rolls = RULES.Sound.RollOff
	return if not isOwnPlot then rolls.Other elseif whoosh then rolls.Whoosh else rolls.Impact
end

function AttackRules.Audible(isOwnPlot: boolean, whoosh: boolean?, distance: number): boolean
	return distance < AttackRules.RollOff(isOwnPlot, whoosh).Max
end

-- Your own plot: full level near it, fading out as the camera goes far from it (OwnFade); another plot: fading out
-- between FadeFrom and FadeTo studs.
local OWN_FADE = { 45, 120 }
function AttackRules.Volume(db: number?, distance: number, isOwnPlot: boolean): number
	if db == nil then
		return 0
	end
	local from, to = RULES.Sound.FadeFrom, RULES.Sound.FadeTo
	if isOwnPlot then
		from, to = OWN_FADE[1], OWN_FADE[2]
	end
	local fade = math.clamp(1 - (distance - from) / (to - from), 0, 1)
	return REFERENCE * 10 ^ (db / 20) * fade
end

local Gate = {}
Gate.__index = Gate

function AttackRules.NewSoundGate()
	return setmetatable({ own = {}, other = {}, last = {}, lastLead = {} }, Gate)
end

-- May a building sound start now? key: the building's (plot and id), so one building never repeats within MinGap.
-- lead: a whoosh (a lead-in): it never takes the last free place, which is kept for an impact; but a building whose
-- last whoosh played over LeadStarve seconds ago may (with all eight attacking, one building's whoosh could otherwise
-- lose every time). The cap itself never grows.
function Gate:Take(now: number, key: string, isOwnPlot: boolean, lead: boolean?): boolean
	local rules = RULES.Sound
	if self.last[key] and now - self.last[key] < rules.MinGap then
		return false
	end
	local list = if isOwnPlot then self.own else self.other
	local limit = if isOwnPlot then rules.MaxAtOnce else rules.OtherMaxAtOnce
	local starved = lead and (self.lastLead[key] == nil or now - self.lastLead[key] > rules.LeadStarve)
	if lead and not starved then
		limit -= 1
	end
	local playing = 0
	for index = #list, 1, -1 do
		if now - list[index] < rules.Length then
			playing += 1
		else
			table.remove(list, index)
		end
	end
	if playing >= limit then
		return false
	end
	table.insert(list, now)
	self.last[key] = now
	if lead then
		self.lastLead[key] = now
	end
	return true
end

function AttackRules.MarkCap(mode: string?): number
	if mode == "Full" then
		return RULES.Marks.Own
	elseif mode == "Reduced" then
		return RULES.Marks.Reduced
	end
	return RULES.Marks.Other
end

function AttackRules.JoltAllowed(mode: string?, soft: boolean, faded: boolean, sinceOwnTap: number): boolean
	return (mode == "Full" or mode == "Reduced") and not soft and not faded and sinceOwnTap >= RULES.Jolt.QuietAfterTap
end

-- The block's faces: outward normals in its own space, and the half-size along each.
local SIDES = { Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis }

function AttackRules.PickFace(blockCFrame: CFrame, size: Vector3, from: Vector3, camera: Vector3, faces: string, height: number,
	lateral: number, avoid: Vector3?): (Vector3, Vector3, boolean)
	local toAttacker = blockCFrame:VectorToObjectSpace(from - blockCFrame.Position)
	local flat = Vector3.new(toAttacker.X, 0, toAttacker.Z)
	flat = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.zAxis
	local toCamera = blockCFrame:VectorToObjectSpace(camera - blockCFrame.Position)
	toCamera = if toCamera.Magnitude > 1e-3 then toCamera.Unit else Vector3.yAxis
	local away = nil
	if avoid and avoid.Magnitude > 1e-3 then
		local local_ = blockCFrame:VectorToObjectSpace(avoid)
		local_ = Vector3.new(local_.X, 0, local_.Z)
		away = if local_.Magnitude > 1e-3 then local_.Unit else nil
	end
	local best, bestScore = nil, -math.huge
	for _, normal in SIDES do
		local facing = normal:Dot(flat)
		if facing > -0.15 then -- (a face turned away from the attacker can't be reached)
			local score = normal:Dot(toCamera) + 0.6 * facing
			if away and normal:Dot(away) > 0.7 then
				score -= 3 -- (your own tap's face: the attacks keep off it)
			end
			if score > bestScore then
				best, bestScore = normal, score
			end
		end
	end
	if faces == "SidesTop" then
		local score = toCamera.Y + 0.25 -- (the top: seen from above, reached by anything arcing or shining down)
		if score > bestScore then
			best, bestScore = Vector3.yAxis, score
		end
	end
	best = best or flat
	local half = size / 2
	local point
	if best == Vector3.yAxis then
		-- on the top, a little towards the attacker
		point = Vector3.new(flat.X * half.X * 0.3, half.Y, flat.Z * half.Z * 0.3)
	else
		-- up the face, and across it towards the attacker (the face's own right: up x normal)
		local across = Vector3.yAxis:Cross(best)
		local side = math.clamp(flat:Dot(across) * 0.8 + lateral * 0.25, -0.6, 0.6)
		local width = math.abs(across.X) * half.X + math.abs(across.Z) * half.Z
		local depth = math.abs(best.X) * half.X + math.abs(best.Z) * half.Z
		point = best * depth + across * side * width + Vector3.new(0, -half.Y + size.Y * math.clamp(height, 0.05, 0.95), 0)
	end
	return blockCFrame:PointToWorldSpace(point), blockCFrame:VectorToWorldSpace(best), best == Vector3.yAxis
end

function AttackRules.SoundSpeed(spec, tier: number): number
	local sound = RULES.Sound
	if spec.Tuned then
		return if spec.Thump then sound.HeavyTunedSpeed else sound.TunedSpeed[math.clamp(tier, 1, 5)]
	end
	return sound.TierSpeed[math.clamp(tier, 1, 5)] * (if spec.Thump then sound.HeavySpeed else 1)
end

return AttackRules
