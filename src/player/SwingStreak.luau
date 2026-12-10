--[[
SwingStreak (client): the Rhythm Streak as your screen shows it (store-assets/visual-review/swings/SWING_SPEC.md,
section 14; docs/GAME_DESIGN.md "The Rhythm Streak"; the rules SwingRules.Streak, settings SwingConfig.Streak). The
server counts the streak and applies its damage (TapService); this predicts it, so the strike's note, the Crescendo,
the HP bar and the meter answer at the contact, and corrects itself from the server's count:
 * SwingStreak.Strike(tier, family) -> { Strikes, Step, Multiplier, Note, Crescendo, Big, StepUp }   at each counted
                                          contact on your block (TapInput): one more strike that landed
 * SwingStreak.Claim() -> number          the strike count sent with a batch (TapBatch's third argument)
 * SwingStreak.Sent(seq)                  that batch went: when the server answers it (TapSeq), the count moves by
                                          the server's difference (its Streak attribute), so the multiplier shown is
                                          always the server's
 * SwingStreak.Resolve(hit)               your strike is the final blow (TapFeedback's prediction): during a streak it
                                          resolves it with a chord (hit.Chord: the cycle's voicing; a Crescendo's own
                                          chord when the final blow is the Crescendo: never two), once a block; the
                                          count goes to 0 with your rescue (GameEvent "Rescue"), never with a fizzle
 * SwingStreak.State() -> (step, multiplier, strikes)
 * SwingStreak.NextMultiplier() -> number   the next strike's multiplier, were it to land now (the finisher's
                                          prediction: TapFeedback.FinalNext)
 * SwingStreak.Changed(info)              info: { Kind = "Strike" | "Step" | "Crescendo" | "Break" | "Resolve" | "Reset"
                                          | "Correct", Step, Multiplier, Strikes, Crescendo?, Big? }
BreakGap after the last strike the streak breaks: the fizzle (from the cycle's second note on), falling from the note
it had, and the meter's shatter. Auto Pick's taps happen on the server and never touch it.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local SwingConfig = require(ReplicatedStorage.SwingConfig)
local SwingRules = require(ReplicatedStorage.SwingRules)
local ClientState = require(script.Parent.ClientState)
local SwingSounds = require(script.Parent.SwingSounds)

local SwingStreak = {}

local player = Players.LocalPlayer
local SETTINGS = SwingConfig.Streak
local tracker = SwingRules.Streak(SETTINGS)
local sent = {} -- [seq] = tracker:Sent() when that batch went
local lastFamily = nil -- the family of the last strike (the fizzle's note)
local resolved = false -- this block's final blow already resolved the streak

local changed = Instance.new("BindableEvent")
SwingStreak.Changed = changed.Event

local function fire(kind: string, extra)
	local strikes = tracker:Strikes()
	local step = SwingRules.StreakStep(strikes, SETTINGS)
	local info = { Kind = kind, Step = step, Strikes = strikes, Multiplier = SwingRules.StreakMultiplier(step, SETTINGS) }
	for key, value in extra or {} do
		info[key] = value
	end
	changed:Fire(info)
end

local function broke(strikes: number)
	-- (after a final blow the prediction saw: no fizzle; the block didn't break if no rescue came, so the next final
	-- blow resolves again)
	local quiet = resolved
	resolved = false
	if SwingRules.StreakShown(strikes, SETTINGS) and not quiet then
		SwingSounds.Fizzle(lastFamily, SwingRules.StreakNote(SwingRules.StreakStep(strikes, SETTINGS), SETTINGS) or SETTINGS.BaseNote)
	end
	fire("Break", { Strikes = 0, Step = 0, Multiplier = 1, Was = strikes })
end

function SwingStreak.Strike(_tier: number?, family: string?)
	local result = tracker:Strike(os.clock())
	if result.Broke then
		broke(result.Broke)
	end
	lastFamily = family or lastFamily
	if result.Crescendo then
		fire("Crescendo", { Crescendo = result.Crescendo, Big = result.Big, Multiplier = result.Multiplier })
	else
		fire(if result.StepUp then "Step" else "Strike")
	end
	return result
end

function SwingStreak.Claim(): number
	return tracker:Sent().Count
end

function SwingStreak.Sent(seq: number)
	sent[seq] = tracker:Sent()
	sent[seq - 40] = nil -- (an answer never comes that late)
end

function SwingStreak.State(): (number, number, number)
	local step = tracker:Step()
	return step, SwingRules.StreakMultiplier(step, SETTINGS), tracker:Strikes()
end

-- The multiplier the next strike would get if it landed now (a gap past BreakGap: the streak starts again): the
-- finisher's prediction (TapFeedback.FinalNext).
function SwingStreak.NextMultiplier(): number
	local strikes = tracker:Strikes()
	if tracker.last and os.clock() - tracker.last > SETTINGS.BreakGap then
		strikes = 0
	end
	return SwingRules.StreakStrikeMultiplier(strikes + 1, SETTINGS)
end

-- The final blow (the strike just counted): during a real streak it resolves with a chord. A Crescendo on that same
-- hit plays its own chord (hit.Crescendo), so the final blow adds none.
function SwingStreak.Resolve(hit)
	local strikes = tracker:Strikes()
	if resolved or not SwingRules.StreakShown(strikes, SETTINGS) then
		return
	end
	resolved = true
	if hit and not hit.Crescendo then
		-- the voicing of the cycle it ends (the next Crescendo's), never the big one
		local cycle = SwingRules.StreakCycle(SETTINGS)
		hit.Chord = SwingRules.StreakVoicing(strikes // cycle + 1, SETTINGS, false)
	end
	fire("Resolve")
end

-- The server's answer to a batch: its count then (Streak, written before TapSeq).
player:GetAttributeChangedSignal("TapSeq"):Connect(function()
	local seq = player:GetAttribute("TapSeq")
	local server = player:GetAttribute("Streak")
	if type(seq) ~= "number" or type(server) ~= "number" then
		return
	end
	local before = tracker:Step()
	if tracker:Correct(server, sent[seq]) ~= 0 and tracker:Step() ~= before then
		fire("Correct")
	end
	sent[seq] = nil
end)

-- Your rescue ends the streak (the server's count goes to 0 with it), quietly: a final blow already resolved it, and
-- one the prediction missed (Shatter Now, Auto Pick) plays nothing.
ClientState.Event("Rescue", function()
	tracker:Reset()
	resolved = false
	fire("Reset")
end)

RunService.Heartbeat:Connect(function()
	local strikes = tracker:Check(os.clock())
	if strikes then
		broke(strikes)
	end
end)

return SwingStreak
