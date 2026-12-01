--[[
EventRules: the seasonal events' pure rules (EventConfig; docs/GAME_DESIGN.md, "Christmas event"), shared by the
server (EventService, IceBlockService, AdventService), the clients and the specs (tests/Event.spec.luau). An event has
no dates: it is on until the developer switches it off (the admin window, saved for every server). Only the advent
calendar follows the date (UTC, worked out here from os.time() numbers, so the server's clock alone decides).

  EventRules.DayNumber("2026-12-01") -> days since 1 Jan 1970        EventRules.Date(time) -> { Year, Month, Day }
  EventRules.IsOn(event, override)             override "On" / "Off" (the admin window, the debug menu) or nil: the
                                               event's DefaultOn
  EventRules.Live(eventId)                     what the server published (the Workspace attribute <Id>On)
  EventRules.LiveAttribute(eventId)            that attribute's name

  Present Blocks:
  EventRules.WrapsBlock(event, roll, mythic, guaranteed)  a new block is a Present Block: roll in [0, 1) under the
                                               Chance, and not a bought Mythic Block nor the first run's guarantee
  EventRules.FirstPresentDue(event, rescued, bookSeen)   the player's first Present Block is due: they've freed
                                               FirstAfterRescues creatures and found no holiday creature yet
  EventRules.PresentCreatures(event, layerNumber)   the holiday creatures a block in that layer can hold
  EventRules.PresentCreature(event, layerNumber, roll)  one of them by Weight (roll in [0, 1)), or nil
  EventRules.PresentChance(event, layerNumber) -> { { Id, Chance } }  each one's chance per new block (for the
                                               info screens)

  The advent calendar (real December dates, UTC):
  EventRules.AdventYear(event, now)            the December its doors belong to: this year's from NewSeasonMonth
                                               (July) on, last year's before it (so January still shows December's)
  EventRules.AdventToday(event, now)           how many doors have unlocked: 0 before 1 December, then the day of
                                               the month, at most Days (and every door after 25 December)
  EventRules.CanOpenDoor(event, opened, day, today) -> (ok, reason?)   reason "BadDay", "Future" or "Opened"
  EventRules.ReadyDoors(event, opened, today) -> number   doors that can be opened now
  EventRules.CleanAdvent(saved, event, now) -> { Year, Opened }   a saved calendar read safely: another year's (or an
                                               unreadable one) starts empty; days out of range and repeats drop
]]
local EventRules = {}

-- Civil dates <-> day numbers (Howard Hinnant's algorithms; proleptic Gregorian calendar).
local function daysFromCivil(y: number, m: number, d: number): number
	y = if m <= 2 then y - 1 else y
	local era = (if y >= 0 then y else y - 399) // 400
	local yoe = y - era * 400
	local mp = (m + 9) % 12
	local doy = (153 * mp + 2) // 5 + d - 1
	local doe = yoe * 365 + yoe // 4 - yoe // 100 + doy
	return era * 146097 + doe - 719468
end

local function civilFromDays(z: number)
	z += 719468
	local era = (if z >= 0 then z else z - 146096) // 146097
	local doe = z - era * 146097
	local yoe = (doe - doe // 1460 + doe // 36524 - doe // 146096) // 365
	local y = yoe + era * 400
	local doy = doe - (365 * yoe + yoe // 4 - yoe // 100)
	local mp = (5 * doy + 2) // 153
	local d = doy - (153 * mp + 2) // 5 + 1
	local m = if mp < 10 then mp + 3 else mp - 9
	return { Year = if m <= 2 then y + 1 else y, Month = m, Day = d }
end

function EventRules.DayNumber(text: string): number
	local y, m, d = string.match(text or "", "^(%d%d%d%d)%-(%d%d)%-(%d%d)$")
	assert(y, "an event date must be YYYY-MM-DD, got " .. tostring(text))
	return daysFromCivil(tonumber(y) :: number, tonumber(m) :: number, tonumber(d) :: number)
end

function EventRules.Date(time: number)
	return civilFromDays(math.floor(time / 86400))
end

function EventRules.IsOn(event, override: string?): boolean
	if override == "On" then
		return true
	elseif override == "Off" then
		return false
	end
	return event.DefaultOn == true
end

function EventRules.LiveAttribute(eventId: string): string
	return eventId .. "On"
end

function EventRules.Live(eventId: string): boolean
	return game:GetService("Workspace"):GetAttribute(EventRules.LiveAttribute(eventId)) == true
end

-- Present Blocks ------------------------------------------------------------------------------------

function EventRules.WrapsBlock(event, roll: number, mythic: boolean?, guaranteed: boolean?): boolean
	local present = event.PresentBlock
	return present ~= nil and not mythic and not guaranteed and roll < present.Chance
end

function EventRules.FirstPresentDue(event, rescued: number, bookSeen): boolean
	local present = event.PresentBlock
	if not present or not present.FirstAfterRescues or (tonumber(rescued) or 0) < present.FirstAfterRescues then
		return false
	end
	for _, entry in present.Creatures do
		if type(bookSeen) == "table" and (tonumber(bookSeen[entry.Id]) or 0) > 0 then
			return false
		end
	end
	return true
end

-- (CreatureConfig is passed in by the callers that have it, so these rules stay plain tables in the specs.)
function EventRules.PresentCreatures(event, layerNumber: number, creatures)
	local list = {}
	for _, entry in event.PresentBlock.Creatures do
		local creature = creatures.Get(entry.Id)
		if creature and creature.FirstLayer <= layerNumber then
			table.insert(list, { Id = entry.Id, Weight = entry.Weight })
		end
	end
	return list
end

function EventRules.PresentCreature(event, layerNumber: number, roll: number, creatures): string?
	local list = EventRules.PresentCreatures(event, layerNumber, creatures)
	local total = 0
	for _, entry in list do
		total += entry.Weight
	end
	local at = roll * total
	for _, entry in list do
		if at < entry.Weight then
			return entry.Id
		end
		at -= entry.Weight
	end
	return if #list > 0 then list[#list].Id else nil
end

function EventRules.PresentChance(event, layerNumber: number, creatures)
	local list = EventRules.PresentCreatures(event, layerNumber, creatures)
	local total = 0
	for _, entry in list do
		total += entry.Weight
	end
	local out = {}
	for _, entry in list do
		table.insert(out, { Id = entry.Id, Chance = event.PresentBlock.Chance * entry.Weight / total, Share = entry.Weight / total })
	end
	return out
end

-- The advent calendar -------------------------------------------------------------------------------

function EventRules.AdventYear(event, now: number): number
	local date = EventRules.Date(now)
	return if date.Month >= event.Advent.NewSeasonMonth then date.Year else date.Year - 1
end

function EventRules.AdventToday(event, now: number): number
	local advent = event.Advent
	local date = EventRules.Date(now)
	if date.Year > EventRules.AdventYear(event, now) then
		return advent.Days -- January to June: December's calendar, every door unlocked
	elseif date.Month < advent.Month then
		return 0
	end
	return math.min(date.Day, advent.Days)
end

function EventRules.CanOpenDoor(event, opened, day, today: number): (boolean, string?)
	local days = event.Advent.Days
	if type(day) ~= "number" or day ~= day or day % 1 ~= 0 or day < 1 or day > days then
		return false, "BadDay"
	end
	if day > today then
		return false, "Future"
	end
	if table.find(opened, day) then
		return false, "Opened"
	end
	return true, nil
end

function EventRules.ReadyDoors(event, opened, today: number): number
	local count = 0
	for day = 1, math.min(today, event.Advent.Days) do
		if not table.find(opened, day) then
			count += 1
		end
	end
	return count
end

function EventRules.CleanAdvent(saved, event, now: number)
	local year = EventRules.AdventYear(event, now)
	local opened = {}
	if type(saved) == "table" and saved.Year == year and type(saved.Opened) == "table" then
		for _, day in saved.Opened do
			if type(day) == "number" and day % 1 == 0 and day >= 1 and day <= event.Advent.Days and not table.find(opened, day) then
				table.insert(opened, day)
			end
		end
	end
	table.sort(opened)
	return { Year = year, Opened = opened }
end

return EventRules
