--[[
FrostPick (client): Auto Pick's swing when you can't swing it yourself (store-assets/visual-review/swings/SWING_SPEC.md,
section 11): you're out of reach, walking or facing away, so a small pick of frost appears at your block's face towards
the camera, raised, strikes it and fades. Auto Pick never moves your character. Settings: SwingConfig.AutoPick.FrostPick.
 * FrostPick.Strike(block, final, onContact)   final: the final blow (FinisherScale times as big); onContact(hit) at
                                               the strike: { Tip = where it meets the face, HitStop = 0, Frost = true }
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local SwingConfig = require(ReplicatedStorage.SwingConfig)
local Effects = require(script.Parent.Effects)
local TapFeedback = require(script.Parent.TapFeedback)

local FrostPick = {}

local SETTINGS = SwingConfig.AutoPick.FrostPick

-- The pick, its pivot (the hand's end) at the origin, the handle along -Z, the head's point down at (0, -drop, -length).
local function build(scale: number): (Model, { BasePart }, { CFrame }, number)
	local length = SETTINGS.Length * scale
	local drop = 0.45 * scale
	local model = Instance.new("Model")
	model.Name = "FrostPick"
	local parts, offsets = {}, {}
	local function add(name: string, size: Vector3, at: CFrame, colour: Color3, material: Enum.Material)
		local part = Instance.new("Part")
		part.Name = name
		part.Size = size
		part.Color = colour
		part.Material = material
		part.Transparency = SETTINGS.Transparency
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
		part.CastShadow = false
		part.Parent = model
		table.insert(parts, part)
		table.insert(offsets, at)
	end
	add("Handle", Vector3.new(0.16, 0.16, length) * Vector3.new(scale, scale, 1), CFrame.new(0, 0, -length / 2), SETTINGS.Handle, Enum.Material.Ice)
	add("Head", Vector3.new(0.18 * scale, drop * 1.7, 0.26 * scale), CFrame.new(0, -drop * 0.15, -length), SETTINGS.Head, Enum.Material.Neon)
	add("Point", Vector3.new(0.12 * scale, drop * 0.45, 0.12 * scale), CFrame.new(0, -drop * 0.8, -length) * CFrame.Angles(math.rad(45), 0, 0), SETTINGS.Head, Enum.Material.Neon)
	return model, parts, offsets, drop
end

function FrostPick.Strike(block: BasePart, final: boolean?, onContact: (any) -> ())
	local scale = if final then SETTINGS.FinisherScale else 1
	local model, parts, offsets, drop = build(scale)
	local point, normal = TapFeedback.StrikePoint(block, nil)
	point -= Vector3.yAxis * block.Size.Y * 0.1 -- (a little below the face's middle)
	local length = SETTINGS.Length * scale
	local pivot = point + normal * (length + SETTINGS.Offset) + Vector3.yAxis * drop
	local hitPose = CFrame.lookAt(pivot, pivot - normal)
	local raised = hitPose * CFrame.Angles(math.rad(SETTINGS.Back), 0, 0)
	model.Parent = Effects.Folder()
	local started = os.clock()
	local struck = false
	local frames = table.create(#parts)
	local connection
	connection = RunService.RenderStepped:Connect(function()
		local t = os.clock() - started
		local pose
		if t < SETTINGS.Strike then
			local share = t / SETTINGS.Strike
			pose = raised:Lerp(hitPose, share * share) -- (accelerating into the strike)
		else
			pose = hitPose
			if not struck then
				struck = true
				local ok, err = pcall(onContact, { Tip = point, HitStop = 0, Frost = true })
				if not ok then
					warn("[Swing] " .. tostring(err))
				end
			end
		end
		local fade = math.clamp((t - SETTINGS.Strike - SETTINGS.Hold) / SETTINGS.Fade, 0, 1)
		for i, part in parts do
			frames[i] = pose * offsets[i]
			part.LocalTransparencyModifier = fade
		end
		workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
		if fade >= 1 or not block.Parent then
			connection:Disconnect()
			model:Destroy()
		end
	end)
end

return FrostPick
