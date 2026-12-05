--[[
DailyRules: the daily rewards calendar, as pure functions (DailyConfig's numbers). Used by DailyService (server),
DailyWindow.client and PlayerData; tested by tests/Daily.spec.luau.

A player's saved calendar (PlayerData, `Daily`): { Day = the next day to claim (1-7), LastClaim = the UTC day number
(os.time() // 86400) of the last claim, 0 = never, Weeks = weeks completed (day 7 claimed) }.
]]
local DailyConfig = require(script.Parent.DailyConfig)

local DailyRules = {}

local DAYS = #DailyConfig.Days

local function isInteger(value, min: number, max: number): boolean
	return type(value) == "number" and value == value and value % 1 == 0 and value >= min and value <= max
end

-- The UTC day number of a time (os.time()).
function DailyRules.Today(now: number): number
	return now // DailyConfig.DaySeconds
end

-- Seconds until the next UTC day starts (the next claim).
function DailyRules.SecondsLeft(now: number): number
	return DailyConfig.DaySeconds - now % DailyConfig.DaySeconds
end

function DailyRules.New()
	return { Day = 1, LastClaim = 0, Weeks = 0 }
end

-- A saved calendar, cleaned. Missing: a new one. Anything that can't be read: nil (the load fails closed: it stops a
-- day paying twice, and day 6 and 7 give exclusive tools).
function DailyRules.Clean(saved)
	if saved == nil then
		return DailyRules.New()
	end
	if not DailyRules.IsClean(saved) then
		return nil
	end
	return { Day = saved.Day, LastClaim = saved.LastClaim, Weeks = saved.Weeks }
end

function DailyRules.IsClean(daily): boolean
	return type(daily) == "table" and isInteger(daily.Day, 1, DAYS) and isInteger(daily.LastClaim, 0, math.huge)
		and isInteger(daily.Weeks, 0, math.huge)
end

-- Is today's reward ready?
function DailyRules.Ready(daily, today: number): boolean
	return daily.LastClaim < today
end

-- A day's rewards (its DailyConfig entry, or its Repeat): from the second week on, or when the day's exclusive tool is
-- already owned (ownedTools: { [tool id] = true }), a day with a Repeat gives that instead.
function DailyRules.Entry(day: number, weeks: number, ownedTools)
	local entry = DailyConfig.Days[day]
	if not entry or not entry.Repeat then
		return entry
	end
	if weeks >= 1 then
		return entry.Repeat
	end
	for _, reward in entry.Rewards do
		if reward.Kind == "ExclusiveTool" and ownedTools and ownedTools[reward.Id] then
			return entry.Repeat
		end
	end
	return entry
end

-- Claims today's reward: the calendar moves to the next day (after day 7: day 1 of a new week). Changes `daily` in
-- place. -> ok, the day claimed, the weeks completed before the claim (its rewards: Entry(day, weeks, owned)); or false
-- and a reason.
function DailyRules.Claim(daily, today: number): (boolean, number?, number?)
	if not DailyRules.Ready(daily, today) then
		return false, nil, nil
	end
	local day, weeks = daily.Day, daily.Weeks
	daily.LastClaim = today
	if day >= DAYS then
		daily.Day = 1
		daily.Weeks += 1
	else
		daily.Day = day + 1
	end
	return true, day, weeks
end

-- The crystals a Crystals reward pays: its minutes of the player's income, at least MinimumPerSecond.
function DailyRules.CrystalAmount(minutes: number, incomePerSecond: number): number
	local income = if type(incomePerSecond) == "number" and incomePerSecond == incomePerSecond and incomePerSecond < math.huge
		then incomePerSecond else 0
	return math.floor(minutes * 60 * math.max(income, DailyConfig.MinimumPerSecond))
end

-- What the window shows today: Claimed (tiles 1..Claimed checked), Ready (the day to claim now, or nil), Weeks (the
-- weeks completed the tiles' rewards belong to: 0 = the first week's).
-- (Day 7 claimed today: the whole week shows checked until tomorrow, with that week's rewards.)
function DailyRules.View(daily, today: number)
	if not DailyRules.Ready(daily, today) and daily.Day == 1 and daily.Weeks >= 1 then
		return { Claimed = DAYS, Ready = nil, Weeks = daily.Weeks - 1 }
	end
	return { Claimed = daily.Day - 1, Ready = if DailyRules.Ready(daily, today) then daily.Day else nil, Weeks = daily.Weeks }
end

-- The analytics funnel DailyStreak's furthest step reached (each day 1-7 once per player ever): the days claimed in
-- the first week.
function DailyRules.FunnelStep(daily): number
	return if daily.Weeks >= 1 then DAYS else daily.Day - 1
end

return DailyRules
