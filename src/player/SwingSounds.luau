--[[
SwingSounds (client): your swing's sounds (SWING_SPEC section 13), through Audio so the Sound effects volume applies.
 * SwingSounds.Whoosh(familyName, tier, chop?)   the whoosh at the strike's start (PickSwing): the family's cue
                                          ("Whoosh<Family>", else "Whoosh"), its pitch lower and its length longer by
                                          the tier's weight (SwingRules.Curve); a fast chop's is quieter and higher.
                                          Quiet until AudioConfig has the cue.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Audio = require(ReplicatedStorage.Audio)
local AudioConfig = require(ReplicatedStorage.AudioConfig)
local SwingRules = require(ReplicatedStorage.SwingRules)

local SwingSounds = {}

-- The family's own cue, else the shared one (nil: none yet).
local function cueFor(base: string, familyName: string?): string?
	local own = base .. (familyName or "")
	if AudioConfig.Sfx[own] then
		return own
	end
	return if AudioConfig.Sfx[base] then base else nil
end

function SwingSounds.Whoosh(familyName: string?, tier: number?, chop: boolean?)
	local name = cueFor("Whoosh", familyName)
	if not name then
		return
	end
	local curve = SwingRules.Curve(tier)
	-- (one sound file: its length grows with a lower pitch; the curve's WhooshLength is met by the pitch's slowing)
	Audio.Play(name, { Speed = curve.WhooshPitch * (if chop then 1.15 else 1), Volume = if chop then 0.6 else 1 })
end

return SwingSounds
