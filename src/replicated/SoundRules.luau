--[[
SoundRules: when a game sound plays (pure rules, no Instances; settings in AudioConfig.Rules; spec
tests/SoundRules.spec.luau). The client scripts ask these, then play through Audio.

 * SoundRules.TapLimiter(settings)            limiter:Allow(now) -> boolean: your own tap sounds, capped
 * SoundRules.TapSpeed(streak, settings, r)   the playback speed of a tap (a fast streak sounds higher)
 * SoundRules.ChipGate(settings, random)      gate:Allow(now, isMine, lastTapAt) -> boolean: a building's hit
 * SoundRules.RescueCue(isMine, rarity, distance, settings) -> (cue name?, volume scale)
 * SoundRules.TickGate(settings, random)      gate:Allow(now, lastTapAt) -> boolean: the income tick
 * SoundRules.PickVariant(count, last, r)     a variant index, never `last` again when there is a choice
The swing's sounds (store-assets/visual-review/swings/SWING_SPEC.md section 13; settings AudioConfig.Swing; SwingSounds
plays them):
 * SoundRules.BagNext(bag, count, r)          a variant never among the last two played (the last one, with 3 or fewer:
                                              with 3, "never the last two" would be a fixed round that always puts
                                              the same variant on the fast chops' every-third accent)
 * SoundRules.Level(db, settings, random)     a Sound.Volume: settings.Reference at db, with a random
                                              +-VolumeJitterDb; SoundRules.Gain(db) the plain factor
 * SoundRules.Pitch(speed, jitter, random)    speed x (1 +- jitter); SoundRules.Semitones(n) a note's speed (2^(n/12))
 * SoundRules.SwingMix(rate, settings)        { Fast, ImpactLength?, SparkleDb } at a tap rate (taps a second)
 * SoundRules.WhooshGate(settings)            gate:Allow(now, rate) -> (plays, dB change): from the fast rate every
                                              WhooshEvery-th swing, quieter, never within WhooshMinGap of the last
 * SoundRules.Voices(max)                     voices:Start(now, length, key) -> the key of the oldest voice still
                                              sounding to fade out, when max already sound (else nil)
 * SoundRules.OtherSwings(settings)           gate:Allow(now, key, chop, distance, maxDistance) -> boolean: another
                                              player's contact (section 11) shows its chips and impact: none beyond
                                              maxDistance; of a fast chop only every ChopEvery-th; at most PerPlayer a
                                              second from one player (key) and Total from everyone. gate:Forget(key)
]]
local SoundRules = {}

-- At most settings.MaxOverlap tap sounds at once (each lasts settings.Length seconds), at least
-- settings.MinGap apart. An autoclicker at any rate gets the same few overlapping sounds.
function SoundRules.TapLimiter(settings)
	local limiter = { playing = {}, last = -math.huge }
	function limiter:Allow(now: number): boolean
		if now - self.last < settings.MinGap then
			return false
		end
		local still = {}
		for _, startedAt in self.playing do
			if now - startedAt < settings.Length then
				table.insert(still, startedAt)
			end
		end
		self.playing = still
		if #still >= settings.MaxOverlap then
			return false
		end
		table.insert(still, now)
		self.last = now
		return true
	end
	function limiter:Playing(now: number): number
		local count = 0
		for _, startedAt in self.playing do
			if now - startedAt < settings.Length then
				count += 1
			end
		end
		return count
	end
	return limiter
end

-- 1 + up to StreakPitch, by how long the fast streak is (Audio adds the entry's own random PitchJitter).
function SoundRules.TapSpeed(streak: number, settings): number
	local share = math.clamp(streak / settings.StreakMax, 0, 1)
	return 1 + settings.StreakPitch * share
end

-- A building's hit on a block: only your own block, at most every MinGap seconds, with Chance, and not
-- just after your own tap (the tap sound covers it). random() -> [0, 1).
function SoundRules.ChipGate(settings, random: () -> number)
	local gate = { last = -math.huge }
	function gate:Allow(now: number, isMine: boolean, lastTapAt: number?): boolean
		if not isMine or now - self.last < settings.MinGap then
			return false
		end
		if lastTapAt and now - lastTapAt < settings.QuietAfterTap then
			return false
		end
		if random() >= settings.Chance then
			self.last = now -- a skipped chance still waits a full gap, so chips stay occasional
			return false
		end
		self.last = now
		return true
	end
	return gate
end

-- Which rescue jingle plays for a shatter, and how loud (a share of the jingle's own volume). Your own:
-- always, full volume. Other players': only settings.Rarities, within settings.MaxDistance studs, quieter.
function SoundRules.RescueCue(isMine: boolean, rarity: string?, distance: number, settings): (string?, number)
	if type(rarity) ~= "string" then
		return nil, 0
	end
	if isMine then
		return "Rescue" .. rarity, 1
	end
	if settings.Rarities[rarity] and distance == distance and distance <= settings.MaxDistance then
		return "Rescue" .. rarity, settings.Volume
	end
	return nil, 0
end

-- The income tick: at most every MinGap seconds, each time with Chance (so it never ticks like a clock),
-- and quiet while you're tapping. random() -> [0, 1).
function SoundRules.TickGate(settings, random: () -> number)
	local gate = { last = -math.huge }
	function gate:Allow(now: number, lastTapAt: number?): boolean
		if now - self.last < settings.MinGap or (lastTapAt and now - lastTapAt < settings.QuietAfterTap) then
			return false
		end
		self.last = now
		return random() < settings.Chance
	end
	return gate
end

-- A shuffle bag (the roulette's key presses: a fast roulette never sounds like one sample over and over): every variant
-- once in a shuffled order, then a new shuffle, never the same variant twice in a row across the refill.
-- bag: a table kept by the caller ({} to start). random(n) -> 1..n. Returns the next variant's index.
function SoundRules.ShuffleNext(bag, count: number, random: (number) -> number): number
	if count <= 1 then
		return 1
	end
	if not bag.order or #bag.order == 0 then
		local order = {}
		for i = 1, count do
			order[i] = i
		end
		for i = count, 2, -1 do
			local j = random(i)
			order[i], order[j] = order[j], order[i]
		end
		if order[1] == bag.last then
			order[1], order[count] = order[count], order[1]
		end
		bag.order = order
	end
	local pick = table.remove(bag.order, 1)
	bag.last = pick
	return pick
end

-- random(n) -> 1..n (math.random's shape).
function SoundRules.PickVariant(count: number, last: number?, random: (number) -> number): number
	if count <= 1 then
		return 1
	end
	if not last or last < 1 or last > count then
		return random(count)
	end
	local pick = random(count - 1)
	return if pick >= last then pick + 1 else pick
end

-- The swing's sounds (section 13) ----------------------------------------------------------------------------

function SoundRules.BagNext(bag, count: number, random: (number) -> number): number
	if count <= 1 then
		return 1
	end
	local memory = if count >= 4 then 2 else 1
	bag.recent = bag.recent or {}
	local choices = {}
	for index = 1, count do
		if not table.find(bag.recent, index) then
			table.insert(choices, index)
		end
	end
	local pick = choices[random(#choices)]
	table.insert(bag.recent, 1, pick)
	while #bag.recent > memory do
		table.remove(bag.recent)
	end
	return pick
end

function SoundRules.Gain(db: number): number
	return 10 ^ (db / 20)
end

-- random() -> [0, 1)
function SoundRules.Level(db: number, settings, random: () -> number): number
	local jitter = (random() * 2 - 1) * settings.VolumeJitterDb
	return settings.Reference * SoundRules.Gain(db + jitter)
end

function SoundRules.Pitch(speed: number, jitter: number, random: () -> number): number
	return speed * (1 + (random() * 2 - 1) * jitter)
end

function SoundRules.Semitones(n: number): number
	return 2 ^ (n / 12)
end

-- rate: taps a second (nil: a single tap)
function SoundRules.SwingMix(rate: number?, settings)
	local fast = settings.Fast
	if rate and rate >= fast.FromRate then
		return { Fast = true, ImpactLength = fast.ImpactLength, SparkleDb = fast.SparkleDb }
	end
	return { Fast = false, ImpactLength = nil, SparkleDb = 0 }
end

function SoundRules.WhooshGate(settings)
	local fast = settings.Fast
	local gate = { count = 0, last = -math.huge }
	function gate:Allow(now: number, rate: number?): (boolean, number)
		self.count += 1
		if rate and rate >= fast.FromRate then
			if self.count % fast.WhooshEvery ~= 0 or now - self.last < fast.WhooshMinGap then
				return false, 0
			end
			self.last = now
			return true, fast.WhooshDb
		end
		self.last = now
		return true, 0
	end
	return gate
end

function SoundRules.Voices(max: number)
	local voices = { playing = {} } -- { { ends, key } } in start order
	function voices:Start(now: number, length: number, key: any): any?
		local still = {}
		for _, voice in self.playing do
			if voice.ends > now then
				table.insert(still, voice)
			end
		end
		self.playing = still
		local steal = nil
		if #still >= max then
			steal = table.remove(still, 1).key
		end
		table.insert(still, { ends = now + length, key = key })
		return steal
	end
	return voices
end

-- Other players' swing contacts (SWING_SPEC section 11; settings SwingConfig.Others): what shows, within a sliding
-- second. A refused contact takes nothing from the budgets.
function SoundRules.OtherSwings(settings)
	local gate = { everyone = {}, players = {}, chops = {} }
	local function prune(list, now: number)
		while list[1] and now - list[1] >= 1 do
			table.remove(list, 1)
		end
	end
	function gate:Allow(now: number, key: any, chop: boolean?, distance: number, maxDistance: number): boolean
		if type(distance) ~= "number" or distance ~= distance or distance > maxDistance then
			return false
		end
		if chop then
			local count = (self.chops[key] or 0) + 1
			self.chops[key] = count
			if count % settings.ChopEvery ~= 0 then
				return false
			end
		end
		local mine = self.players[key]
		if not mine then
			mine = {}
			self.players[key] = mine
		end
		prune(mine, now)
		prune(self.everyone, now)
		if #mine >= settings.PerPlayer or #self.everyone >= settings.Total then
			return false
		end
		table.insert(mine, now)
		table.insert(self.everyone, now)
		return true
	end
	function gate:Forget(key: any)
		self.players[key] = nil
		self.chops[key] = nil
	end
	return gate
end

return SoundRules
