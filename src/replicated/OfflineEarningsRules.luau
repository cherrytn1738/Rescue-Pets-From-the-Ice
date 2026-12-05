--[[
OfflineEarningsRules: what a player earned while they were away. Pure functions, so
tests/OfflineEarnings.spec.luau can run every case; the server (OfflineEarnings) applies them, the
popup (OfflineEarningsPopup.client) only shows the result.

Time comes from the server's clock only: PlayerData saves os.time() as LeftAt with every save (the
final save on leaving, or the last autosave before a crash), and the next join compares it with
os.time(). A time that can't be read, or one later than now, pays nothing.

What earns, and how much per second, is up to the game (OfflineEarnings.SetEarner). These rules
only turn "income per second" and "seconds away" into an amount, with the rate and the cap below.
]]
local OfflineEarningsRules = {}

-- The tuning (docs/GAME_DESIGN.md, "Technical design": building income only, at 50%, capped at 2 hours).
--  Rate        the share of normal income earned while away (0.5 = half).
--  CapSeconds  each income source earns for at most this many seconds of its own income: 2 hours
--              away at 50% is 3,600 seconds of income, so the time away stops counting after 2 hours.
OfflineEarningsRules.Settings = {
	Rate = 0.5,
	CapSeconds = 3600,
}

local function isWholePositive(value): boolean
	return type(value) == "number" and value == value and value > 0 and value < math.huge and value % 1 == 0
end

-- A saved LeftAt as it may be trusted: a whole number of seconds after 1970, or nil.
function OfflineEarningsRules.CleanLeftAt(value): number?
	return if isWholePositive(value) then value else nil
end

-- Seconds between leaving (the saved server time) and now; 0 when leftAt can't be read, or when the
-- gap is negative (a clock that went back, or a time in the future).
function OfflineEarningsRules.SecondsAway(leftAt, now): number
	if not isWholePositive(leftAt) or type(now) ~= "number" or now ~= now or now == math.huge then
		return 0
	end
	return math.max(0, math.floor(now - leftAt))
end

-- What one income source earned: Rate x its income for the time away, at most CapSeconds of its own
-- income.
function OfflineEarningsRules.Earnings(incomePerSecond: number, secondsAway: number, settings): number
	if type(incomePerSecond) ~= "number" or incomePerSecond ~= incomePerSecond or incomePerSecond <= 0 or incomePerSecond == math.huge then
		return 0
	end
	if type(secondsAway) ~= "number" or secondsAway ~= secondsAway or secondsAway <= 0 then
		return 0
	end
	return incomePerSecond * math.min(secondsAway * settings.Rate, settings.CapSeconds)
end

-- Every source's earnings. sources: { { key, income } }. Returns { [key] = amount } (sources that
-- earned something) and the total. Each source is capped on its own.
function OfflineEarningsRules.Plan(sources, secondsAway: number, settings)
	local amounts, total = {}, 0
	for _, source in sources do
		local amount = OfflineEarningsRules.Earnings(source.income, secondsAway, settings)
		if amount > 0 then
			amounts[source.key] = amount
			total += amount
		end
	end
	return amounts, total
end

-- The reminder over Roblox's own menu (OfflineReminder.client; docs/GAME_DESIGN.md "Offline reminder"): "YOU CAN EARN
-- CRYSTALS WHILE YOU'RE OFFLINE" in two bands, one across the top of the screen and one across the bottom, in the space
-- Roblox's menu leaves free.
--  MenuShare   the share of the screen's height Roblox's menu covers (estimated: a phone's covers more, a console's too)
--  MinBand     the least height a band needs (px): its text at least 13 px, with room round it
--  MaxBand     the most a band takes (px), and Lines (a band's text on one line, or two when that reads better: a
--              band too narrow for one line at MinText wraps)
OfflineEarningsRules.Reminder = {
	Text = "YOU CAN EARN CRYSTALS WHILE YOU'RE OFFLINE",
	MenuShare = { Desktop = 0.78, Phone = 0.86, Console = 0.8 },
	MinBand = 22,
	MaxBand = 120,
	MinText = 13,
}

-- Only a promise that's true: the reminder shows when the player's offline earner pays something (their building
-- income, published by the server as the OfflinePerSecond attribute: 0 with no buildings).
function OfflineEarningsRules.ShowsReminder(offlinePerSecond, settings): boolean
	return OfflineEarningsRules.Earnings(offlinePerSecond, 60, settings or OfflineEarningsRules.Settings) > 0
end

-- The bands' heights (px) for a screen: { Top, Bottom } (0 = not shown). Each band gets half the space the menu
-- leaves free, at most MaxBand; with too little for two, only the top one; with too little for one, none.
-- device: "Desktop", "Phone" or "Console".
function OfflineEarningsRules.ReminderBands(screenHeight: number, device: string)
	local config = OfflineEarningsRules.Reminder
	local share = config.MenuShare[device] or config.MenuShare.Desktop
	local free = math.max(0, screenHeight * (1 - share))
	local each = math.min(config.MaxBand, free / 2)
	if each >= config.MinBand then
		return { Top = each, Bottom = each }
	elseif free >= config.MinBand then
		return { Top = math.min(config.MaxBand, free), Bottom = 0 }
	end
	return { Top = 0, Bottom = 0 }
end

-- Whether earning stopped before the player came back (the popup says so).
function OfflineEarningsRules.IsCapped(secondsAway: number, settings): boolean
	return secondsAway * settings.Rate > settings.CapSeconds
end

-- The rule in words, for the welcome-back popup: "You earn half your building income for up to 2 hours
-- away." (from the settings: the share, and how long away until the cap is reached).
function OfflineEarningsRules.RuleText(settings): string
	local share = if settings.Rate == 0.5 then "half" elseif settings.Rate == 1 then "all"
		else `{math.floor(settings.Rate * 100 + 0.5)}% of`
	local awaySeconds = settings.CapSeconds / settings.Rate
	local hours = awaySeconds / 3600
	local away = if hours == 1 then "1 hour" elseif hours % 1 == 0 then `{hours} hours`
		else OfflineEarningsRules.Describe(awaySeconds)
	return `You earn {share} your building income for up to {away} away.`
end

-- "45s", "6m 46s", "3h 12m", "2d 5h".
function OfflineEarningsRules.Describe(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	if seconds < 60 then
		return `{seconds}s`
	elseif seconds < 3600 then
		local minutes, rest = seconds // 60, seconds % 60
		return if rest > 0 then `{minutes}m {rest}s` else `{minutes}m`
	elseif seconds < 86400 then
		local hours, minutes = seconds // 3600, (seconds % 3600) // 60
		return if minutes > 0 then `{hours}h {minutes}m` else `{hours}h`
	end
	local days, hours = seconds // 86400, (seconds % 86400) // 3600
	return if hours > 0 then `{days}d {hours}h` else `{days}d`
end

return OfflineEarningsRules
