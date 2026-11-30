--[[
EventService: whether each seasonal event (EventConfig) is on in this server. Server only.

 - On from the server's clock (UTC, EventRules.IsOn), checked every CHECK_SECONDS, so an event starts and ends by
   itself within seconds of its dates.
 - An override turns an event on or off early: the admin window's command does it for EVERY server (saved in the
   IcePets_LiveOps store, key EventOverrides, and sent to the running servers over MessagingService; every server
   reads the store at start and again every REFRESH_SECONDS, in case a message was missed); "Calendar" goes back
   to the dates. In Studio nothing is saved or sent (Studio never touches live stores): the debug menu's action
   and the admin command both change this test server only.
 - Published as the Workspace attribute <Id>On (ChristmasOn) for every client; [Event] lines in Output.

  EventService.IsOn(eventId) -> boolean
  EventService.OnChanged(callback)          callback(eventId, on) whenever an event turns on or off
  EventService.SetHere(eventId, state)      this server only ("On", "Off", "Calendar"): the debug menu
  EventService.SetEverywhere(eventId, state) -> (ok, message?)   every server: the admin window
  EventService.Override(eventId) -> "On" | "Off" | nil
]]
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local MessagingService = game:GetService("MessagingService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local EventConfig = require(ReplicatedStorage.EventConfig)
local EventRules = require(ReplicatedStorage.EventRules)

local EventService = {}

local STORE_NAME = "IcePets_LiveOps"
local STORE_KEY = "EventOverrides"
local TOPIC = "EventOverride"
local CHECK_SECONDS = 5
local REFRESH_SECONDS = 300
local STATES = { On = true, Off = true, Calendar = true }

local overrides = {} -- [event id] = "On" | "Off" (nil: the calendar)
local live = {} -- [event id] = what is published
local listeners = {}

local function clean(value): string?
	return if value == "On" or value == "Off" then value else nil
end

local function refresh()
	local now = os.time()
	for _, event in EventConfig.Events do
		local on = EventRules.IsOn(event, now, overrides[event.Id])
		if live[event.Id] ~= on then
			live[event.Id] = on
			Workspace:SetAttribute(EventRules.LiveAttribute(event.Id), on)
			print(`[Event] {event.Id} is {if on then "ON" else "off"} ({overrides[event.Id] or "calendar"})`)
			for _, callback in listeners do
				task.spawn(callback, event.Id, on)
			end
		end
	end
end

function EventService.IsOn(eventId: string): boolean
	return live[eventId] == true
end

function EventService.Override(eventId: string): string?
	return overrides[eventId]
end

function EventService.OnChanged(callback)
	table.insert(listeners, callback)
end

function EventService.SetHere(eventId: string, state: string): boolean
	if not EventConfig.Get(eventId) or not STATES[state] then
		return false
	end
	overrides[eventId] = clean(state)
	refresh()
	return true
end

local function store()
	return DataStoreService:GetDataStore(STORE_NAME)
end

local function readSaved()
	for attempt = 1, 3 do
		local ok, saved = pcall(function()
			return store():GetAsync(STORE_KEY)
		end)
		if ok then
			if type(saved) == "table" then
				for _, event in EventConfig.Events do
					overrides[event.Id] = clean(saved[event.Id])
				end
			end
			return true
		end
		warn(`[Event] couldn't read the event overrides (try {attempt}): {saved}`)
		task.wait(attempt * 2)
	end
	return false
end

function EventService.SetEverywhere(eventId: string, state: string): (boolean, string?)
	if not EventConfig.Get(eventId) or not STATES[state] then
		return false, "unknown event or state"
	end
	if RunService:IsStudio() then
		EventService.SetHere(eventId, state)
		return true, "Studio: this server only (nothing saved or sent to live servers)"
	end
	local ok, problem = pcall(function()
		store():UpdateAsync(STORE_KEY, function(saved)
			saved = if type(saved) == "table" then saved else {}
			saved[eventId] = clean(state)
			return saved
		end)
	end)
	if not ok then
		return false, tostring(problem)
	end
	EventService.SetHere(eventId, state)
	local sent, sendProblem = pcall(MessagingService.PublishAsync, MessagingService, TOPIC, HttpService:JSONEncode({ Event = eventId, State = state }))
	if not sent then
		return true, `saved; the running servers pick it up within {REFRESH_SECONDS // 60} minutes ({sendProblem})`
	end
	return true, nil
end

function EventService.Start()
	if not RunService:IsStudio() then
		-- the saved overrides first (a few seconds at most), so a server doesn't build the decorations and then take
		-- them down again
		local done = false
		task.spawn(function()
			readSaved()
			done = true
		end)
		local started = os.clock()
		while not done and os.clock() - started < 5 do
			task.wait(0.1)
		end
		local ok, problem = pcall(MessagingService.SubscribeAsync, MessagingService, TOPIC, function(message)
			local decoded = type(message) == "table" and type(message.Data) == "string" and select(2, pcall(HttpService.JSONDecode, HttpService, message.Data))
			if type(decoded) == "table" and EventConfig.Get(decoded.Event) and STATES[decoded.State] then
				overrides[decoded.Event] = clean(decoded.State)
				refresh()
			end
		end)
		if not ok then
			warn(`[Event] can't hear event switches from other servers: {problem}`)
		end
		task.spawn(function()
			while true do
				task.wait(REFRESH_SECONDS)
				if readSaved() then
					refresh()
				end
			end
		end)
	end
	refresh()
	task.spawn(function()
		while true do
			task.wait(CHECK_SECONDS)
			refresh()
		end
	end)
end

return EventService
