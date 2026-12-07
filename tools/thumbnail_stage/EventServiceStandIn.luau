--[[
EventServiceStandIn: the thumbnail stage's stand-in for the game's EventService (src/server/EventService.luau), which
PlayerHats requires. The real one reads the live-ops DataStore and MessagingService; the stage never touches either:
every event counts as on, and nothing ever changes.
]]
local EventService = {}

function EventService.IsOn(_eventId: string): boolean
	return true
end

function EventService.OnChanged(_callback)
	return { Disconnect = function() end }
end

return EventService
