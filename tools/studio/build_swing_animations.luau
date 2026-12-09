--[[
build_swing_animations.luau: turns SwingConfig's poses (every family's variants and dips, with the Swing Lab's tuning:
SwingTuning) into KeyframeSequences (SwingAnimations.Build) and returns each one serialized as an
.rbxm file (hex), for tools/make_swing_animations.py (which writes store-assets/animations/PickSwing<Name>.rbxm for
tools/upload_models.py to upload as group Animations). Run in Edit mode with Rojo synced. Nothing is left in the
place.
]]
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SerializationService = game:GetService("SerializationService")

-- (fresh copies: Studio's require keeps the first copy it loaded in a session, which may be older than Rojo's; the
-- tuning beside SwingConfig, as in ReplicatedStorage)
local fresh = Instance.new("Folder")
for _, name in { "SwingTuning", "SwingConfig", "SwingAnimations" } do
	ReplicatedStorage[name]:Clone().Parent = fresh
end
local SwingConfig = require(fresh.SwingConfig)
local SwingAnimations = require(fresh.SwingAnimations)
fresh:Destroy()

local function hex(data: buffer): string
	local parts = table.create(buffer.len(data))
	for i = 0, buffer.len(data) - 1 do
		parts[i + 1] = string.format("%02x", buffer.readu8(data, i))
	end
	return table.concat(parts)
end

-- NAMES (set before the script by tools/make_swing_animations.py: a batch, since MCP cuts a long answer off): just
-- these; "?list" returns every animation's name instead.
local wanted = NAMES
if wanted == "?list" then
	local names = {}
	for name in SwingConfig.R15 do
		table.insert(names, name)
	end
	table.sort(names)
	return HttpService:JSONEncode(names)
end
local out = {}
for name, frames in SwingConfig.R15 do
	if wanted and not table.find(wanted, name) then
		continue
	end
	local sequence = SwingAnimations.Build(name, frames)
	out["PickSwing" .. name] = hex(SerializationService:SerializeInstancesAsync({ sequence }))
	sequence:Destroy()
end
return HttpService:JSONEncode(out)
