--[[
SwingRules: the swing's rules, pure (no Instances; settings in SwingConfig; spec tests/SwingRules.spec.luau). The plan
is store-assets/visual-review/swings/SWING_SPEC.md.

 * SwingRules.Weight(tier) -> w             0 at tier 1, 1 at SwingConfig.WeightTier (18); the exclusive tools'
                                            look tiers 19 and 20 sit just past 1
 * SwingRules.Curve(tier) -> curve           every weight factor at that tier (section 8): Playback, HitStop, Nudge,
                                            ChipCount, ChipSize, ImpactPitch, WhooshPitch, WhooshLength, BodyDb (nil:
                                            no body thump yet), SmearTransparency, SmearLifetime, and W
 * SwingRules.Timing(family, tier) -> t      a family's swing timing at that tier, in seconds from the click (WindUp,
                                            Hang, Contact, HitStop, Rebound, Length, CancelAt)
 * SwingRules.Buffer(settings) -> buffer     the click buffer: buffer:Push(now, item) -> boolean (false: full, the
                                            click is dropped); buffer:Take(now) -> (clickedAt, item) or nil (the oldest
                                            click still fresh; stale ones are dropped); buffer:Count(); buffer:Clear()
 * SwingRules.Ledger(settings) -> ledger     your contacts' damage the server hasn't counted yet: ledger:Add(damage)
                                            (a counted contact), ledger:Sent(seq, now) (the taps so far went in batch
                                            seq), ledger:Ack(seq) (TapSeq: every batch up to seq is counted),
                                            ledger:Outstanding(now) (the damage still to come; a batch unanswered for
                                            settings.MaxAge seconds stops counting), ledger:Clear()
 * SwingRules.Rhythm(settings) -> rhythm   the click rate and its mode (section 7; settings SwingConfig.Rhythm):
                                            rhythm:Click(now) -> mode ("Single" or "Fast": the fast chops from
                                            Fast.EnterRate taps a second, back to single swings after Fast.LeaveAfter
                                            clicks below Fast.LeaveRate, or at once after a ResetGap pause);
                                            rhythm:Gap() (the smoothed gap between clicks, seconds; nil: no rate yet);
                                            rhythm:Chop() -> (side "Left"/"Right", accent) for the next chop (every
                                            Fast.AccentEvery-th is the accent); rhythm:Reset()
 * SwingRules.SwingSpeed(contact, stop, natural, gap, waited, settings) -> speed   a single swing's playback: its own
                                            (natural) speed, quicker (up to MaxSpeed times) from HurryFrom taps a
                                            second, so it reaches its cancel window (the contact at that speed, the
                                            hit-stop, CancelAfter) as the next click arrives; `waited`: how long its
                                            click waited in the buffer (made up for)
 * SwingRules.ChopSpeed(w, stop, gap, waited, settings) -> speed   a fast chop's: slower by tier (1 / (1 + TierSlow
                                            w)), but always fast enough to fit the gap (at most Fast.MaxSpeed)
 * SwingRules.ShownHp(serverHp, outstanding, heldHp) -> hp   the HP to show: the server's minus the damage still to
                                            come, never below the held sliver (heldHp) the final blow needs (the final
                                            blow's prediction is its own rule)
 * Reach (section 6, SwingConfig.Reach): SwingRules.StrikeDistance(family, tier); SwingRules.FaceDistance(offset, halfX,
   halfZ) (a point's horizontal distance outside the block's footprint); SwingRules.ReachAction(distance, strike) ->
   "Swing" | "Dash" | "StepBack" | "TooFar"; SwingRules.Counts(distance, strike) (a contact counts: the tool reached the
   ice); SwingRules.DashSeconds / DashSpeed (the eased dash); SwingRules.DashTarget(offset, toward, halfX, halfZ,
   strike) (where a dash ends: on the face you're in front of; off a corner, the camera picks one of its two faces)
 * The Rhythm Streak (section 14, settings SwingConfig.Streak), a repeating cycle of HitsPerStep x Steps strikes
   (StreakCycle): StreakPosition(strikes) (1 to 32), StreakStep(strikes) (the note step, 1 to Steps: a step every
   HitsPerStep strikes; 0 before the first), StreakCrescendo(strikes) (the cycle's last strike: which Crescendo in a
   row, or nil), StreakBig(n) (every BigEvery-th), StreakVoicing(n, settings, big) (its chord's semitones),
   StreakMultiplier(step) (1 + BonusPerStep for each step above the first: the meter's number),
   StreakStrikeMultiplier(strikes) (the strike's damage to the ice: the Crescendo's x on a Crescendo, else its step's),
   StreakCap (the most any strike gets), StreakShown(strikes) (past the first note: the meter and the fizzle),
   StreakNote(step) (BaseNote + the scale's semitones; nil at step 0), StreakLabel(multiplier) (the meter's "x1.25":
   rounded down, never more than it is). SwingRules.Streak(settings): the client's count (streak:Strike(now),
   :Check(now) for a break, :Sent(), :Correct(server, sent), :Reset()). SwingRules.ServerStreak(state, now, allowed,
   claim, settings, batchSeconds) -> the sum of the allowed taps' multipliers (TapService: the batch's damage to the
   ice is TapDamage times it), and each tap's multiplier in the order they were struck.
 * The damage numbers (each hit's damage to the ice, popping up at its contact: TapFeedback; settings
   EffectsConfig.DamageNumbers): SwingRules.HitDamage(tapDamage, multiplier, settings) (one hit's damage: the TapDamage
   attribute times its streak multiplier, capped by StreakCap, as IceBlockService.Damage applies it);
   SwingRules.EncodeHits(seq, damages) / DecodeHits(text) (a batch's real per-hit damages, the server's TapHits
   attribute: "seq d1 d2 ..."; Auto Pick's AutoHit: "id d"); SwingRules.DamageLook(hit, settings) (the number's size,
   colour, pop and badge: warmer and a little bigger up the streak's 8 notes, the Crescendo's big gold with its "x3",
   the finisher's the biggest, Auto Pick's smaller and dimmer).
 * SwingRules.FinalBlow(serverHp, outstanding, hitDamage, awaitTap) -> boolean   the next contact breaks the block: it
   waits for your hit, or the HP shown minus that hit's damage (its streak multiplier in) reaches 0
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SwingConfig = require(ReplicatedStorage.SwingConfig)

local SwingRules = {}

function SwingRules.Weight(tier: number?): number
	return math.max(0, ((tier or 1) - 1) / (SwingConfig.WeightTier - 1))
end

function SwingRules.Curve(tier: number?)
	local w = SwingRules.Weight(tier)
	local k = SwingConfig.Weight
	local body = k.Body
	return {
		W = w,
		Playback = 1 + k.Playback * w,
		HitStop = 1 + k.HitStop * w,
		Nudge = 1 + k.Nudge * w,
		ChipCount = 1 + k.ChipCount * w,
		ChipSize = 1 + k.ChipSize * w,
		ImpactPitch = 1 - k.ImpactPitch * w,
		WhooshPitch = 1 - k.WhooshPitch * w,
		WhooshLength = 1 + k.WhooshLength * w,
		BodyDb = if w >= body.From then body.FromDb + (body.ToDb - body.FromDb) * math.min(1, (w - body.From) / (1 - body.From)) else nil,
		SmearTransparency = math.max(0, k.Smear.Transparency - k.Smear.TransparencyDrop * w),
		SmearLifetime = k.Smear.Lifetime + k.Smear.LifetimeGrowth * w,
	}
end

-- A family's timing at a tier: the authored tier-1 times stretched by the tier's playback; the hit-stop grows by its own
-- factor. CancelAt: the earliest the next swing may start (contact + hit-stop + CancelAfter).
function SwingRules.Timing(familyName: string?, tier: number?)
	local base = SwingConfig.Family(familyName).Timing
	local curve = SwingRules.Curve(tier)
	local stretch = curve.Playback
	local timing = {
		WindUp = base.WindUp * stretch,
		Hang = base.Hang * stretch,
		Contact = base.Contact * stretch,
		HitStop = base.HitStop * curve.HitStop,
		Rebound = base.Rebound * stretch,
		Length = base.Length * stretch,
	}
	timing.CancelAt = timing.Contact + timing.HitStop + SwingConfig.Rhythm.CancelAfter
	return timing
end

-- The finisher's timing at a tier (SWING_SPEC section 10; SwingConfig.Finisher): its own timeline stretched by the
-- tier's playback like every swing; its hit-stop HitStop + HitStopPerWeight x w; its nudge Nudge times the swing's.
function SwingRules.FinisherTiming(familyName: string?, tier: number?)
	local finish = SwingConfig.Finisher
	local base = SwingConfig.Family(familyName).Finisher
	local curve = SwingRules.Curve(tier)
	local stretch = curve.Playback
	local timing = {
		WindUp = base.WindUpEnd * stretch,
		Contact = base.ImpactAt * stretch,
		HitStop = finish.HitStop + finish.HitStopPerWeight * curve.W,
		Length = base.Length * stretch,
		Nudge = curve.Nudge * finish.Nudge,
	}
	timing.CancelAt = timing.Contact + timing.HitStop + SwingConfig.Rhythm.CancelAfter
	return timing
end

-- Whether the next swing should be the finisher: its contact is predicted to break the block (FinalBlow, with the
-- strike's damage after the streak's multiplier) and there is room for the creature (a full inventory holds the block:
-- never predicted then).
function SwingRules.FinisherNext(serverHp: number, outstanding: number, hitDamage: number, awaitTap: boolean?, hasRoom: boolean): boolean
	return hasRoom and SwingRules.FinalBlow(serverHp, outstanding, hitDamage, awaitTap)
end

-- The click buffer: clicks that wait for the swing in progress to reach its contact.
function SwingRules.Buffer(settings)
	local buffer = { clicks = {} }
	function buffer:Push(now: number, item: any?): boolean
		self:Drop(now)
		if #self.clicks >= settings.BufferSize then
			return false
		end
		table.insert(self.clicks, { at = now, item = item })
		return true
	end
	-- (clicks older than BufferMaxAge are dropped: no stale swings)
	function buffer:Drop(now: number)
		while self.clicks[1] and now - self.clicks[1].at > settings.BufferMaxAge do
			table.remove(self.clicks, 1)
		end
	end
	function buffer:Take(now: number)
		self:Drop(now)
		local click = table.remove(self.clicks, 1)
		if click then
			return click.at, click.item
		end
		return nil
	end
	function buffer:Count(): number
		return #self.clicks
	end
	function buffer:Clear()
		table.clear(self.clicks)
	end
	return buffer
end

-- The damage of your counted contacts that the server hasn't counted yet (SWING_SPEC section 10), and of Auto Pick's
-- swings shown before the server lands them (section 11: Expect(id, damage), ended by AckAuto(the AutoSeq attribute)).
function SwingRules.Ledger(settings)
	local ledger = { unsent = 0, batches = {}, autos = {}, autoAcked = 0 }
	function ledger:Add(damage: number)
		if type(damage) == "number" and damage == damage and damage > 0 and damage < math.huge then
			self.unsent += damage
		end
	end
	function ledger:Sent(seq: number, now: number)
		if self.unsent > 0 then
			table.insert(self.batches, { seq = seq, at = now, damage = self.unsent })
		end
		self.unsent = 0
	end
	function ledger:Ack(seq: number)
		while self.batches[1] and self.batches[1].seq <= seq do
			table.remove(self.batches, 1)
		end
	end
	function ledger:Expect(id: number, damage: number, now: number)
		-- the server's AutoSeq can arrive before this client's own contact: an answered swing adds nothing
		if id <= self.autoAcked then
			return
		end
		if type(damage) == "number" and damage == damage and damage > 0 and damage < math.huge then
			table.insert(self.autos, { id = id, at = now, damage = damage })
		end
	end
	function ledger:AckAuto(id: number)
		self.autoAcked = math.max(self.autoAcked, id)
		for index = #self.autos, 1, -1 do
			if self.autos[index].id <= id then
				table.remove(self.autos, index)
			end
		end
	end
	function ledger:Outstanding(now: number): number
		while self.batches[1] and now - self.batches[1].at > settings.MaxAge do
			table.remove(self.batches, 1)
		end
		local total = self.unsent
		for _, batch in self.batches do
			total += batch.damage
		end
		for index = #self.autos, 1, -1 do
			local auto = self.autos[index]
			if now - auto.at > settings.MaxAge then
				table.remove(self.autos, index)
			else
				total += auto.damage
			end
		end
		return total
	end
	function ledger:Clear()
		self.unsent = 0
		table.clear(self.batches)
		table.clear(self.autos)
	end
	return ledger
end

-- Rhythm (section 7; settings SwingConfig.Rhythm) -------------------------------------------------------------

function SwingRules.Rhythm(settings)
	local fast = settings.Fast
	local rhythm = { gap = nil, last = nil, mode = "Single", slow = 0, chops = 0, side = "Right" }
	function rhythm:Click(now: number): string
		local gap = if self.last then now - self.last else nil
		self.last = now
		if not gap or gap >= settings.ResetGap then
			self.gap, self.mode, self.slow, self.chops = nil, "Single", 0, 0 -- (a pause: afresh)
			return self.mode
		end
		self.gap = if self.gap then self.gap + settings.RateSmoothing * (gap - self.gap) else gap
		local rate = 1 / math.max(self.gap, 1e-3)
		if self.mode == "Single" then
			if rate >= fast.EnterRate then
				self.mode, self.slow, self.chops = "Fast", 0, 0
			end
		elseif rate < fast.LeaveRate then
			self.slow += 1
			if self.slow >= fast.LeaveAfter then
				self.mode, self.slow, self.chops = "Single", 0, 0
			end
		else
			self.slow = 0
		end
		return self.mode
	end
	function rhythm:Gap(): number?
		return self.gap
	end
	function rhythm:Chop(): (string, boolean)
		self.chops += 1
		self.side = if self.side == "Left" then "Right" else "Left"
		return self.side, self.chops % fast.AccentEvery == 0
	end
	function rhythm:Reset()
		self.gap, self.last, self.mode, self.slow, self.chops = nil, nil, "Single", 0, 0
	end
	return rhythm
end

-- (the playback that brings a contact `contact` track-seconds away to the time left: never slower than `slowest`)
local function fitting(contact: number, left: number): number
	return contact / math.max(left, 1e-3)
end

function SwingRules.SwingSpeed(contact: number, stop: number, natural: number, gap: number?, waited: number?, settings): number
	if not gap or 1 / gap < settings.HurryFrom then
		return natural
	end
	local needed = fitting(contact, gap - (waited or 0) - stop - settings.CancelAfter)
	return natural * math.clamp(needed / natural, 1, settings.MaxSpeed)
end

function SwingRules.ChopSpeed(w: number, stop: number, gap: number?, waited: number?, settings): number
	local fast = settings.Fast
	local own = 1 / (1 + fast.TierSlow * w)
	if not gap then
		return own
	end
	local needed = fitting(fast.WindUp + fast.Strike, gap - (waited or 0) - stop - settings.CancelAfter)
	return math.clamp(needed, own, fast.MaxSpeed)
end

-- Reach (section 6; settings SwingConfig.Reach) ---------------------------------------------------------------

-- Where a family's tool lands on the ice at contact: the root's horizontal distance from the block's face, at a tier
-- (measured for each tier's own tool; otherwise the family's first tier plus PerTier a tier).
function SwingRules.StrikeDistance(familyName: string?, tier: number?): number
	local reach = SwingConfig.Reach
	local family = if familyName and reach.StrikeDistance[familyName] then familyName else "Pick"
	tier = math.clamp(math.floor(tier or 1), 1, 20)
	local measured = reach.Measured[family] and reach.Measured[family][tier]
	if measured then
		return measured
	end
	return reach.StrikeDistance[family] + reach.PerTier * (tier - 1)
end

-- How far a point is outside a block's footprint, horizontally: offset is the point in the block's frame (from its
-- centre), half the footprint's half sizes. 0 inside.
function SwingRules.FaceDistance(offset: Vector3, halfX: number, halfZ: number): number
	local dx = math.max(math.abs(offset.X) - halfX, 0)
	local dz = math.max(math.abs(offset.Z) - halfZ, 0)
	return math.sqrt(dx * dx + dz * dz)
end

-- What a click does from this far off the face: "Swing" in place (within the window), "Dash" in, "StepBack" out, or
-- "TooFar" (nothing).
function SwingRules.ReachAction(distance: number, strike: number): string
	local reach = SwingConfig.Reach
	if distance > reach.DashFrom then
		return "TooFar"
	elseif distance > strike + reach.Outside then
		return "Dash"
	elseif distance < strike - reach.Inside then
		return "StepBack"
	end
	return "Swing"
end

-- Whether a contact from this far off the face counts (the tool reached the ice).
function SwingRules.Counts(distance: number, strike: number): boolean
	local reach = SwingConfig.Reach
	return distance <= strike + reach.Outside + reach.CountSlack
end

-- A dash of `distance` studs at `speed`, eased in and out over `ease` seconds: its length in seconds, and its speed
-- `t` seconds in (a short dash never reaches full speed: a triangle).
function SwingRules.DashSeconds(distance: number, speed: number, ease: number): number
	if distance <= 0 then
		return 0
	elseif distance >= speed * ease then
		return distance / speed + ease
	end
	return 2 * math.sqrt(distance * ease / speed)
end
function SwingRules.DashSpeed(t: number, distance: number, speed: number, ease: number): number
	local total = SwingRules.DashSeconds(distance, speed, ease)
	if t <= 0 or t >= total then
		return 0
	end
	local peak = if distance >= speed * ease then speed else 2 * distance / total
	local ramp = math.min(ease, total / 2)
	return peak * math.min(1, t / ramp, (total - t) / ramp)
end
-- How far the dash has gone `t` seconds in (the integral of DashSpeed): 0 at the start, `distance` at the end.
function SwingRules.DashTravel(t: number, distance: number, speed: number, ease: number): number
	local total = SwingRules.DashSeconds(distance, speed, ease)
	if t <= 0 or total <= 0 then
		return 0
	elseif t >= total then
		return distance
	end
	local peak = if distance >= speed * ease then speed else 2 * distance / total
	local ramp = math.min(ease, total / 2)
	if t <= ramp then
		return peak * t * t / (2 * ramp)
	elseif t >= total - ramp then
		return distance - peak * (total - t) ^ 2 / (2 * ramp)
	end
	return peak * ramp / 2 + peak * (t - ramp)
end

-- Where a dash ends, in the block's frame: `strike` studs straight out from the face you stand out from (the side of
-- the block you're facing), level with where you stand along it (kept off the corners). Off a corner (beyond two faces
-- at once) the camera chooses between that corner's two faces: the one whose outward side looks most toward `toward`
-- (the camera; block frame, horizontal). Inside the footprint (no face to stand out from) the camera's face. Returns the
-- spot's offset (Y 0) and the face's outward normal.
function SwingRules.DashTarget(offset: Vector3, toward: Vector3, halfX: number, halfZ: number, strike: number): (Vector3, Vector3)
	local beyondX = math.abs(offset.X) > halfX
	local beyondZ = math.abs(offset.Z) > halfZ
	local normal
	if beyondX and not beyondZ then
		normal = Vector3.new(math.sign(offset.X), 0, 0)
	elseif beyondZ and not beyondX then
		normal = Vector3.new(0, 0, math.sign(offset.Z))
	elseif beyondX and beyondZ then -- (off a corner: the camera picks one of its two faces)
		local sx, sz = math.sign(offset.X), math.sign(offset.Z)
		normal = if sx * toward.X > sz * toward.Z then Vector3.new(sx, 0, 0) else Vector3.new(0, 0, sz)
	elseif math.abs(toward.X) * halfZ > math.abs(toward.Z) * halfX then -- (the side the direction leaves the box through)
		normal = Vector3.new(math.sign(toward.X), 0, 0)
	else
		normal = Vector3.new(0, 0, if toward.Z < 0 then -1 else 1)
	end
	if normal.X ~= 0 then
		return Vector3.new(normal.X * (halfX + strike), 0, math.clamp(offset.Z, -halfZ * 0.6, halfZ * 0.6)), normal
	end
	return Vector3.new(math.clamp(offset.X, -halfX * 0.6, halfX * 0.6), 0, normal.Z * (halfZ + strike)), normal
end

function SwingRules.ShownHp(serverHp: number, outstanding: number, heldHp: number): number
	return math.max(serverHp - outstanding, math.min(serverHp, heldHp))
end

function SwingRules.FinalBlow(serverHp: number, outstanding: number, hitDamage: number, awaitTap: boolean?): boolean
	if awaitTap then
		return true
	end
	return serverHp - outstanding - hitDamage <= 0
end

-- The Rhythm Streak (section 14) --------------------------------------------------------------------------------

-- The cycle's length in strikes (32: 4 a note, 8 notes); its last strike is the Crescendo.
function SwingRules.StreakCycle(settings): number
	return math.max(1, settings.HitsPerStep * settings.Steps)
end

-- Where the strikes-th strike of a streak falls in its cycle: 1 to the cycle's length (0: no strike yet).
function SwingRules.StreakPosition(strikes: number, settings): number
	if strikes < 1 then
		return 0
	end
	return (strikes - 1) % SwingRules.StreakCycle(settings) + 1
end

-- The note step of the strikes-th strike: 1 (do) for the cycle's first HitsPerStep strikes, up to Steps (high do); 0
-- before the first strike.
function SwingRules.StreakStep(strikes: number, settings): number
	local position = SwingRules.StreakPosition(strikes, settings)
	if position == 0 then
		return 0
	end
	return math.clamp(math.ceil(position / settings.HitsPerStep), 1, settings.Steps)
end

-- The strikes-th strike is a Crescendo (the cycle's last): which one in a row (1, 2, ...), else nil.
function SwingRules.StreakCrescendo(strikes: number, settings): number?
	local cycle = SwingRules.StreakCycle(settings)
	if strikes >= cycle and strikes % cycle == 0 then
		return strikes // cycle
	end
	return nil
end

-- The n-th Crescendo in a row is a big one (every BigEvery-th).
function SwingRules.StreakBig(crescendo: number?, settings): boolean
	return crescendo ~= nil and crescendo >= 1 and settings.BigEvery >= 1 and crescendo % settings.BigEvery == 0
end

-- The chord of the n-th Crescendo in a row (or of a final blow that resolves the streak before its n-th): its notes in
-- semitones from the family's do (BaseNote added), the cycle's voicing in turn, the big one's on every BigEvery-th.
function SwingRules.StreakVoicing(crescendo: number, settings, big: boolean?): { number }
	local voicings = settings.Voicings
	local chosen = if big and settings.BigVoicing then settings.BigVoicing else voicings[(math.max(1, crescendo) - 1) % #voicings + 1]
	local notes = {}
	for i, semitones in chosen do
		notes[i] = semitones + settings.BaseNote
	end
	return notes
end

-- A note step's damage multiplier: 1 at the first note, BonusPerStep more each step above it (the meter's number).
function SwingRules.StreakMultiplier(step: number, settings): number
	if step < 1 then
		return 1
	end
	return 1 + settings.BonusPerStep * (math.min(step, settings.Steps) - 1)
end

-- The strikes-th strike's multiplier on its damage to the ice: the Crescendo's on the cycle's last strike, else its
-- step's.
function SwingRules.StreakStrikeMultiplier(strikes: number, settings): number
	if SwingRules.StreakCrescendo(strikes, settings) then
		return settings.Crescendo
	end
	return SwingRules.StreakMultiplier(SwingRules.StreakStep(strikes, settings), settings)
end

-- The most any strike gets (the server's cap on a batch's average): the Crescendo or the top note's.
function SwingRules.StreakCap(settings): number
	return math.max(settings.Crescendo, SwingRules.StreakMultiplier(settings.Steps, settings))
end

-- A real streak, worth a meter and a fizzle: past the cycle's first note.
function SwingRules.StreakShown(strikes: number, settings): boolean
	return strikes > settings.HitsPerStep
end

-- The meter's label: "x1.25". Two decimals at most, rounded down (1.1875 reads "x1.18"), so it never shows more than the
-- strike really does; trailing zeros dropped ("x1.5").
function SwingRules.StreakLabel(multiplier: number): string
	local hundredths = math.floor(multiplier * 100 + 1e-6)
	local text = string.format("%d.%02d", hundredths // 100, hundredths % 100)
	text = string.gsub(text, "0+$", "")
	text = string.gsub(text, "%.$", "")
	return "x" .. text
end

function SwingRules.StreakNote(step: number, settings): number?
	if step < 1 then
		return nil
	end
	return settings.BaseNote + settings.Scale[math.min(step, #settings.Scale)]
end

-- The client's count. streak:Strike(now) at each counted contact -> { Strikes, Step, Multiplier (this strike's),
-- Note, Crescendo (which in a row, or nil), Big, StepUp, Broke (the strike count a break just before this strike
-- ended, or nil) }; streak:Check(now) -> the strike count it had if BreakGap has passed since the last strike (it
-- breaks: the count goes to 0), else nil; streak:Sent() -> { Count, Epoch } for a batch sent now;
-- streak:Correct(server, sent) moves the count by the server's difference for that batch, unless the streak broke or
-- reset since it was sent (its Epoch). streak:Reset() (a rescue: no fizzle).
function SwingRules.Streak(settings)
	local streak = { strikes = 0, last = nil, epoch = 0 }
	local function breakNow(self)
		local strikes = self.strikes
		self.strikes = 0
		self.epoch += 1
		return strikes
	end
	function streak:Strike(now: number)
		local broke = nil
		if self.last and now - self.last > settings.BreakGap and self.strikes > 0 then
			broke = breakNow(self)
		end
		local before = SwingRules.StreakStep(self.strikes, settings)
		self.strikes += 1
		self.last = now
		local step = SwingRules.StreakStep(self.strikes, settings)
		local crescendo = SwingRules.StreakCrescendo(self.strikes, settings)
		return {
			Strikes = self.strikes,
			Step = step,
			Multiplier = SwingRules.StreakStrikeMultiplier(self.strikes, settings),
			Note = SwingRules.StreakNote(step, settings),
			Crescendo = crescendo,
			Big = SwingRules.StreakBig(crescendo, settings),
			StepUp = step > before,
			Broke = broke,
		}
	end
	function streak:Check(now: number): number?
		if self.strikes > 0 and self.last and now - self.last > settings.BreakGap then
			return breakNow(self)
		end
		return nil
	end
	function streak:Sent()
		return { Count = self.strikes, Epoch = self.epoch }
	end
	function streak:Correct(server: number, sent): number
		if not sent or sent.Epoch ~= self.epoch then
			return 0
		end
		local difference = server - sent.Count
		if difference ~= 0 then
			self.strikes = math.max(0, self.strikes + difference)
			if self.strikes == 0 then
				self.epoch += 1
			end
		end
		return difference
	end
	function streak:Reset()
		self.strikes, self.last = 0, nil
		self.epoch += 1
	end
	function streak:Step(): number
		return SwingRules.StreakStep(self.strikes, settings)
	end
	function streak:Strikes(): number
		return self.strikes
	end
	return streak
end

-- The server's count for one batch (TapService). state: { Count, LastAt } kept per player; now: the batch's arrival;
-- allowed: its taps the server takes (those over the cap or out of range add nothing); claim: the client's strike count
-- after the batch's last tap (anything but a number: no streak). No batch for BreakGap + batchSeconds + ServerLag: the
-- count starts from 0. The batch's count is the lower of the claim and the count plus the taps allowed (a lower claim
-- only loses damage: it's how the client reports a break inside a batch). Each tap gets its strike number: the batch's
-- last taps end on that count; when the count is smaller than the batch, its first taps continue the old streak.
-- Returns the sum of the allowed taps' multipliers, each tap's multiplier (in the order struck) and how many of them
-- were a Crescendo (analytics).
function SwingRules.ServerStreak(state, now: number, allowed: number, claim, settings, batchSeconds: number): (number, { number }, number)
	if state.LastAt and now - state.LastAt > settings.BreakGap + batchSeconds + settings.ServerLag then
		state.Count = 0
	end
	if allowed <= 0 then
		return 0, {}, 0
	end
	state.LastAt = now
	local previous = state.Count or 0
	local crescendos = 0
	local bound = previous + allowed
	local count = if type(claim) == "number" and claim == claim then math.clamp(math.floor(claim), 0, bound) else 0
	local function multiplier(strike: number): number
		if SwingRules.StreakCrescendo(strike, settings) then
			crescendos += 1
		end
		return SwingRules.StreakStrikeMultiplier(strike, settings)
	end
	local total = 0
	local hits = {} -- each tap's multiplier, in the order they were struck
	if count == 0 then
		total = allowed
		for i = 1, allowed do
			hits[i] = 1
		end
	else
		local tail = math.min(count, allowed)
		for strike = previous + 1, previous + (allowed - tail) do
			local m = multiplier(strike) -- (a break inside the batch: the old streak's tail first)
			total += m
			table.insert(hits, m)
		end
		for strike = count - tail + 1, count do
			local m = multiplier(strike)
			total += m
			table.insert(hits, m)
		end
	end
	state.Count = count
	return total, hits, crescendos
end

-- One hit's damage to the ice: the tap's damage (the TapDamage attribute: the tool, Frost Touch, pets and every damage
-- extra) times its Rhythm Streak multiplier (a note's bonus, or the Crescendo's x3), never past StreakCap: what
-- IceBlockService.Damage applies (iceExtra).
function SwingRules.HitDamage(tapDamage: number, multiplier: number?, settings): number
	local m = if type(multiplier) == "number" and multiplier == multiplier then math.max(1, multiplier) else 1
	return tapDamage * math.min(m, SwingRules.StreakCap(settings))
end

-- A batch's real per-hit damages, as the server publishes them (TapHits: "seq d1 d2 ..."; AutoHit: "id d").
function SwingRules.EncodeHits(seq: number, damages: { number }): string
	local parts = { string.format("%d", seq) }
	for _, damage in damages do
		table.insert(parts, string.format("%.17g", damage))
	end
	return table.concat(parts, " ")
end

function SwingRules.DecodeHits(text: any): (number?, { number })
	if type(text) ~= "string" then
		return nil, {}
	end
	local seq, damages = nil, {}
	for word in string.gmatch(text, "%S+") do
		local value = tonumber(word)
		if seq == nil then
			seq = value
		elseif value and value == value and value >= 0 and value < math.huge then
			table.insert(damages, value)
		end
	end
	return seq, damages
end

local function mix(a: Color3, b: Color3, t: number): Color3
	return a:Lerp(b, math.clamp(t, 0, 1))
end

-- How a damage number looks (settings: EffectsConfig.DamageNumbers). hit: { Step (the streak's note, 1-8; 0: none), StepUp,
-- Crescendo, Final or Finisher, Auto or AutoId (Auto Pick's: smaller and dimmer, unless it's the finisher) }. Returns { Size (px at 1080p), Colour, Pop (its overshoot), Transparency,
-- Badge ("x3" beside it, or nil), Kind }.
function SwingRules.DamageLook(hit, settings)
	hit = hit or {}
	if (hit.Auto or type(hit.AutoId) == "number") and not (hit.Final or hit.Finisher) then
		local auto = settings.Auto
		return { Kind = "Auto", Size = auto.Size, Colour = auto.Colour, Pop = settings.Pop, Transparency = auto.Transparency }
	end
	local steps = settings.Steps
	local step = math.clamp(if type(hit.Step) == "number" then hit.Step else 0, 0, steps)
	local t = math.max(0, step - 1) / math.max(1, steps - 1) -- (do: the plain number; high do: the warmest and biggest)
	-- the colour warms along the keyframes, step by step
	local keys = settings.Warmth
	local colour = keys[1]
	local span = (#keys - 1) * t
	local index = math.min(#keys - 1, math.floor(span) + 1)
	colour = mix(keys[index], keys[index + 1], span - (index - 1))
	local look = {
		Kind = "Streak",
		Size = settings.Size * (1 + settings.Grow * t),
		Colour = colour,
		Pop = if hit.StepUp and step > 1 then settings.StepPop else settings.Pop,
		Transparency = 0,
	}
	if hit.Crescendo then
		look.Kind, look.Size, look.Colour, look.Pop = "Crescendo", settings.Crescendo.Size, settings.Crescendo.Colour, settings.Crescendo.Pop
		look.Badge = SwingRules.StreakLabel(hit.Multiplier or SwingConfig.Streak.Crescendo)
	end
	if hit.Final or hit.Finisher then
		look.Kind = if hit.Crescendo then "Crescendo" else "Finisher"
		look.Size = math.max(look.Size, settings.Finisher.Size)
		look.Pop = math.max(look.Pop, settings.Finisher.Pop)
		if not hit.Crescendo then
			look.Colour = mix(look.Colour, settings.Finisher.Colour, 0.6)
		end
	end
	return look
end

return SwingRules
