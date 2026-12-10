--[[
SwingStreak (client): the Rhythm Streak as your screen shows it (store-assets/visual-review/swings/SWING_SPEC.md,
section 14; docs/GAME_DESIGN.md "The Rhythm Streak"; the rules SwingRules.Streak, settings SwingConfig.Streak). The
server counts the streak and applies its damage (TapService); this predicts it, so the strike's note, the HP bar and
the meter answer at the contact, and corrects itself from the server's count:
 * SwingStreak.Strike(tier) -> { Step, Multiplier, Note, Top, StepUp }   at each counted contact on your block
                                          (TapInput): one more strike that landed
 * SwingStreak.Claim() -> number          the strike count sent with a batch (TapBatch's third argument)
 * SwingStreak.Sent(seq)                  that batch went: when the server answers it (TapSeq), the count moves by
                                          the server's difference (its Streak attribute), so the multiplier shown is
                                          always the server's
 * SwingStreak.Resolve(tier)              your strike is the final blow (TapFeedback's prediction): during a streak,
                                          the resolving chord (once a block); the count goes to 0 with your rescue
                                          (GameEvent "Rescue"), never with a fizzle
 * SwingStreak.State() -> (step, multiplier)
 * SwingStreak.NextMultiplier() -> number   the next strike's multiplier, were it to land now (the finisher's
                                          prediction: TapFeedback.FinalNext)
 * SwingStreak.Changed(info)              info: { Kind = "Strike" | "Step" | "Break" | "Resolve" | "Reset" | "Correct",
                                          Step, Multiplier }
BreakGap after the last strike the streak breaks: the fizzle, falling from the note it had, and the meter's shatter.
Auto Pick's taps happen on the server and never touch it.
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
local lastTier = nil -- the tier of the last strike (the fizzle's pitch)
local resolved = false -- this block's final blow already played the chord

local changed = Instance.new("BindableEvent")
SwingStreak.Changed = changed.Event

local function fire(kind: string, step: number?)
	local now = step or tracker:Step()
	changed:Fire({ Kind = kind, Step = now, Multiplier = SwingRules.StreakMultiplier(now, SETTINGS) })
end

local function broke(step: number)
	-- (after a final blow the prediction saw: no fizzle; the block didn't break if no rescue came, so the next final
	-- blow plays its chord)
	local quiet = resolved
	resolved = false
	if step >= 1 and not quiet then
		SwingSounds.Fizzle(lastTier, SwingRules.StreakNote(step, SETTINGS) or SETTINGS.BaseNote)
	end
	fire("Break", 0)
end

function SwingStreak.Strike(tier: number?)
	local result = tracker:Strike(os.clock())
	if result.Broke then
		broke(result.Broke)
	end
	lastTier = tier
	fire(if result.StepUp then "Step" else "Strike", result.Step)
	return result
end

function SwingStreak.Claim(): number
	return tracker:Sent().Count
end

function SwingStreak.Sent(seq: number)
	sent[seq] = tracker:Sent()
	sent[seq - 40] = nil -- (an answer never comes that late)
end

function SwingStreak.State(): (number, number)
	local step = tracker:Step()
	return step, SwingRules.StreakMultiplier(step, SETTINGS)
end

-- The multiplier the next strike would get if it landed now (a gap past BreakGap: the streak starts again): the
-- finisher's prediction (TapFeedback.FinalNext).
function SwingStreak.NextMultiplier(): number
	local strikes = tracker.strikes
	if tracker.last and os.clock() - tracker.last > SETTINGS.BreakGap then
		strikes = 0
	end
	return SwingRules.StreakMultiplier(SwingRules.StreakStep(strikes + 1, SETTINGS), SETTINGS)
end

function SwingStreak.Resolve(tier: number?)
	local step = tracker:Step()
	if resolved or step < 1 then
		return
	end
	resolved = true
	SwingSounds.Chord(tier)
	fire("Resolve", step)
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
	fire("Reset", 0)
end)

RunService.Heartbeat:Connect(function()
	local step = tracker:Check(os.clock())
	if step then
		broke(step)
	end
end)

return SwingStreak
