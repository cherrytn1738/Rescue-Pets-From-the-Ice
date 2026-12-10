--[[
SwingAnimations: turns SwingConfig's pose tables into KeyframeSequences (R15). The same builder serves:
 * tools/studio/build_swing_animations.luau (Edit mode): the .rbxm files uploaded as the group's Animations;
 * the Swing Lab (SwingLab.client, Studio only): temporary animations for poses being tuned, registered with
   KeyframeSequenceProvider so they play without an upload (only on your own screen, only in Studio).

 * SwingAnimations.Build(name, frames) -> KeyframeSequence   "PickSwing<name>": one Keyframe per frame, each animated
                                         part a Pose under its joint's Part0 (SwingConfig.R15Parents; the parts on the
                                         way are Poses of weight 0), eased per frame (Ease "In", "Out" or "InOut" to the
                                         next keyframe, SwingConfig.EasingStyle: CubicV2), and a KeyframeMarker per name
                                         in a frame's Markers. A hold (SwingConfig.IsHold) loops at Movement priority;
                                         the swings and stances play once at Action
 * SwingAnimations.Register(name, frames) -> string?   (Studio only) the temporary id of a fresh build, or nil
 * SwingAnimations.StudioBuilt() -> { [name] = id }   (Studio, SwingConfig.StudioBuildsPoses) every animation built
                                         from the poses and registered, once per client (PickSwing plays them). A
                                         build's id is a hash of its content, the same on every client, so ToolFX
                                         names other players' swings by it too.
]]
local KeyframeSequenceProvider = game:GetService("KeyframeSequenceProvider")
local RunService = game:GetService("RunService")

local SwingConfig = require(script.Parent.SwingConfig)

local SwingAnimations = {}

-- The easing: SwingConfig's style, or (an engine without it) the legacy Cubic, whose In and Out run the other way round.
local function easing(ease: string?): (Enum.PoseEasingStyle, Enum.PoseEasingDirection)
	local ok, style = pcall(function()
		return (Enum.PoseEasingStyle :: any)[SwingConfig.EasingStyle]
	end)
	local legacy = not ok or style == nil
	if legacy then
		style = Enum.PoseEasingStyle.Cubic
	end
	local direction = if ease == "InOut" then Enum.PoseEasingDirection.InOut
		elseif (ease == "In") ~= legacy then Enum.PoseEasingDirection.In
		else Enum.PoseEasingDirection.Out
	return style, direction
end

function SwingAnimations.Build(name: string, frames): KeyframeSequence
	local parents = SwingConfig.R15Parents
	local hold = SwingConfig.IsHold(name)
	local sequence = Instance.new("KeyframeSequence")
	sequence.Name = "PickSwing" .. name
	sequence.Loop = hold
	sequence.Priority = if hold then Enum.AnimationPriority.Movement else Enum.AnimationPriority.Action
	for _, frame in frames do
		local keyframe = Instance.new("Keyframe")
		keyframe.Time = frame.Time
		local poses = {}
		local function poseFor(part: string): Pose
			if poses[part] then
				return poses[part]
			end
			local pose = Instance.new("Pose")
			pose.Name = part
			local entry = frame.Poses[part]
			if entry then
				pose.CFrame = SwingConfig.PoseCFrame(entry)
				pose.Weight = 1
				pose.EasingStyle, pose.EasingDirection = easing(frame.Ease)
			else
				pose.Weight = 0 -- (a joint on the way to an animated one: not animated itself)
			end
			local parent = parents[part]
			pose.Parent = if parent then poseFor(parent) else keyframe
			poses[part] = pose
			return pose
		end
		for part in frame.Poses do
			poseFor(part)
		end
		for _, markerName in frame.Markers or {} do
			local marker = Instance.new("KeyframeMarker")
			marker.Name = markerName
			marker.Parent = keyframe
		end
		keyframe.Parent = sequence
	end
	return sequence
end

function SwingAnimations.Register(name: string, frames): string?
	if not RunService:IsStudio() then
		return nil
	end
	local sequence = SwingAnimations.Build(name, frames)
	local ok, id = pcall(KeyframeSequenceProvider.RegisterKeyframeSequence, KeyframeSequenceProvider, sequence)
	if not ok then
		warn("[Swing] couldn't register " .. name .. ": " .. tostring(id))
		return nil
	end
	return id
end

local studioBuilt = nil
function SwingAnimations.StudioBuilt(): { [string]: string }
	if studioBuilt or not (RunService:IsStudio() and SwingConfig.StudioBuildsPoses) then
		return studioBuilt or {}
	end
	studioBuilt = {}
	for name, frames in SwingConfig.R15 do
		studioBuilt[name] = SwingAnimations.Register(name, frames)
	end
	return studioBuilt
end

return SwingAnimations
