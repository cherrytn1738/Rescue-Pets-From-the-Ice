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
 * SwingRules.ShownHp(serverHp, outstanding, heldHp) -> hp   the HP to show: the server's minus the damage still to
                                            come, never below the held sliver (heldHp) the final blow needs (the final
                                            blow's prediction is its own rule)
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

-- The damage of your counted contacts that the server hasn't counted yet (SWING_SPEC section 10).
function SwingRules.Ledger(settings)
	local ledger = { unsent = 0, batches = {} }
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
	function ledger:Outstanding(now: number): number
		while self.batches[1] and now - self.batches[1].at > settings.MaxAge do
			table.remove(self.batches, 1)
		end
		local total = self.unsent
		for _, batch in self.batches do
			total += batch.damage
		end
		return total
	end
	function ledger:Clear()
		self.unsent = 0
		table.clear(self.batches)
	end
	return ledger
end

function SwingRules.ShownHp(serverHp: number, outstanding: number, heldHp: number): number
	return math.max(serverHp - outstanding, math.min(serverHp, heldHp))
end

return SwingRules
