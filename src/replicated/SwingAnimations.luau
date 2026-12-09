--[[
SwingAnimations: turns SwingConfig's pose tables into KeyframeSequences (R15). The same builder serves:
 * tools/studio/build_swing_animations.luau (Edit mode): the .rbxm files uploaded as the group's Animations;
 * the Swing Lab (SwingLab.client, Studio only): temporary animations for poses being tuned, registered with
   KeyframeSequenceProvider so they play without an upload (only on your own screen, only in Studio).

 * SwingAnimations.Build(name, frames) -> KeyframeSequence   "PickSwing<name>": one Keyframe per frame, each animated
                                         part a Pose under its joint's Part0 (SwingConfig.R15Parents; the parts on the
                                         way are Poses of weight 0), eased per frame (Ease "In"/"Out", cubic), and a
                                         KeyframeMarker per name in a frame's Markers
 * SwingAnimations.Register(name, frames) -> string?   (Studio only) the temporary id of a fresh build, or nil
]]
local KeyframeSequenceProvider = game:GetService("KeyframeSequenceProvider")
local RunService = game:GetService("RunService")

local SwingConfig = require(script.Parent.SwingConfig)

local SwingAnimations = {}

function SwingAnimations.Build(name: string, frames): KeyframeSequence
	local parents = SwingConfig.R15Parents
	local sequence = Instance.new("KeyframeSequence")
	sequence.Name = "PickSwing" .. name
	sequence.Loop = false
	sequence.Priority = Enum.AnimationPriority.Action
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
				pose.EasingStyle = Enum.PoseEasingStyle.Cubic
				pose.EasingDirection = if frame.Ease == "In" then Enum.PoseEasingDirection.In else Enum.PoseEasingDirection.Out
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

return SwingAnimations
