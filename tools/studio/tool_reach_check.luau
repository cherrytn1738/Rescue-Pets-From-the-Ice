--[[
tool_reach_check.luau - where every tool's strike lands on your ice block (a solo Play's CLIENT, through MCP
execute_luau; the client's Studio must be in Play with you on your plot's tapping spot).

For each tier in TIERS: asks the debug menu for that tool tier, sends you home (the tapping spot, facing the ice),
then plays each of its swing's variants and their stances (SwingConfig.Swing: the heavy ones for tiers 14-18) from
SwingConfig.AnimationIds (in Studio with SwingConfig.StudioBuildsPoses: built from SwingConfig's poses and registered),
freezes it at ImpactAt and measures:
 * Tip: the Tip attachment's distance to the block's surface (negative = inside the ice);
 * Deepest: how far the deepest corner of any of the tool's parts goes into the block (0 = never inside);
 * Avatar: the smallest gap between the tool's parts (Handle excepted) and your torso and head boxes (negative =
   clipping through the body), measured over the whole swing every 0.03 s.
Prints one line per tier and variant. Set TIERS before running (default: every tier).
POSES = true returns JSON instead: the block, and the tool's Handle and the torso and head at impact and every 0.03 s
of the swing, for tools/tool_reach.py, which measures with the tools' real points (a part's box overstates a big
open head like the Cosmic Pick's orbit).
]]
local TIERS = TIERS or { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18 }
-- AT_STRIKE (default): stand at the tier's strike distance from the face (SwingRules.StrikeDistance: where a swing
-- lands); AT_RING: against the ring round the ice (MapConfig.BlockRing.Gap from the face: as close as a player gets)
local AT_STRIKE = if AT_STRIKE == nil then true else AT_STRIKE
local AT_RING = if AT_RING == nil then not AT_STRIKE else AT_RING

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local SwingConfig = require(RS.SwingConfig)
local SwingAnimations = require(RS.SwingAnimations)
local SwingRules = require(RS.SwingRules)
local MapConfig = require(RS.MapConfig)
local UpgradeConfig = require(RS.UpgradeConfig)
local me = Players.LocalPlayer

local function dbg(action, args)
	return RS.DebugRequest:InvokeServer("Run", { Action = action, Target = me.UserId, Args = args or {}, Confirmed = true })
end

local function myBlock()
	-- (IceBlocks.client builds each plot's block in Workspace.ClientIce.IceView<plot index>)
	for _, plot in workspace.Plots:GetChildren() do
		if plot:GetAttribute("Owner") == me.UserId then
			local view = workspace:FindFirstChild("ClientIce") and workspace.ClientIce:FindFirstChild("IceView" .. tostring(plot:GetAttribute("Index")))
			return view and view:FindFirstChild("IceBlock")
		end
	end
	return nil
end

-- signed distance from a point to a box (negative inside)
local function boxDistance(cf: CFrame, size: Vector3, p: Vector3): number
	local l = cf:PointToObjectSpace(p)
	local h = size / 2
	local q = Vector3.new(math.abs(l.X) - h.X, math.abs(l.Y) - h.Y, math.abs(l.Z) - h.Z)
	local outside = Vector3.new(math.max(q.X, 0), math.max(q.Y, 0), math.max(q.Z, 0)).Magnitude
	return outside + math.min(math.max(q.X, q.Y, q.Z), 0)
end

local function corners(part: BasePart)
	local out, h = {}, part.Size / 2
	for _, sx in { -1, 1 } do
		for _, sy in { -1, 1 } do
			for _, sz in { -1, 1 } do
				table.insert(out, part.CFrame * Vector3.new(sx * h.X, sy * h.Y, sz * h.Z))
			end
		end
	end
	table.insert(out, part.Position)
	return out
end

local lines, records = {}, {}
local function cf(c: CFrame)
	return { c:GetComponents() }
end
for _, tier in TIERS do
	dbg("SetToolTier", { Tier = tier })
	task.wait(1.4)
	dbg("SendHome")
	task.wait(1.2)
	local character = me.Character
	local tool = character:FindFirstChild("IceTool")
	local block = myBlock()
	if not tool or not block then
		table.insert(lines, `T{tier}: no tool or block`)
		continue
	end
	if AT_RING or AT_STRIKE then
		-- (on the face toward the tapping spot: the root at the strike distance, or half a stud clear of the ring)
		local root = character.HumanoidRootPart
		local here = block.CFrame:PointToObjectSpace(root.Position)
		local away = if math.abs(here.X) > math.abs(here.Z) then Vector3.new(math.sign(here.X), 0, 0) else Vector3.new(0, 0, math.sign(here.Z))
		local reach = math.abs(away.X) > math.abs(away.Z) and block.Size.X / 2 or block.Size.Z / 2
		local out = if AT_STRIKE then SwingRules.StrikeDistance(UpgradeConfig.Tools[tier] and UpgradeConfig.Tools[tier].Family, tier)
			else MapConfig.BlockRing.Gap + MapConfig.BlockRing.Thickness / 2 + 1
		local spot = block.CFrame * (away * (reach + out))
		root.CFrame = CFrame.lookAt(Vector3.new(spot.X, root.Position.Y, spot.Z), Vector3.new(block.Position.X, root.Position.Y, block.Position.Z))
		root.AssemblyLinearVelocity = Vector3.zero
		task.wait(0.5)
	end
	local animator = character.Humanoid:FindFirstChildOfClass("Animator")
	local info = UpgradeConfig.Tools[tier]
	-- the tier's own swing: its family's, with the Heavy pose set blended in by the tier's weight (as PickSwing plays it)
	local family, blend = SwingConfig.Swing(info.Family, tier)
	local body = { character:FindFirstChild("UpperTorso"), character:FindFirstChild("LowerTorso"), character:FindFirstChild("Head") }
	for _, variant in family.Variants do
		local function load(name, weight)
			local id = if SwingConfig.StudioBuildsPoses then SwingAnimations.Register(name, SwingConfig.R15[name])
				elseif (SwingConfig.AnimationIds.R15[name] or 0) > 0 then "rbxassetid://" .. SwingConfig.AnimationIds.R15[name]
				else nil
			if not id then
				return nil
			end
			local anim = Instance.new("Animation")
			anim.AnimationId = id
			local loaded = animator:LoadAnimation(anim)
			loaded.Priority = Enum.AnimationPriority.Action4
			loaded:Play(0, math.max(weight, 1e-3))
			loaded:AdjustSpeed(0)
			return loaded
		end
		local track = load(variant, 1 - blend)
		local stance = load(SwingConfig.StanceOf(variant), 1 - blend)
		local playing = { track, stance }
		if blend > 0 then
			table.insert(playing, load(variant .. "Heavy", blend))
			table.insert(playing, load(variant .. "HeavyStance", blend))
		end
		if not track then
			table.insert(lines, `T{tier} {variant}: no animation`)
			continue
		end
		local avatarGap, deepest = math.huge, 0
		local record = { Tier = tier, Variant = variant, Block = { CFrame = cf(block.CFrame), Size = { block.Size.X, block.Size.Y, block.Size.Z } },
			BodySizes = {}, Frames = {} }
		for _, b in body do
			table.insert(record.BodySizes, { b.Size.X, b.Size.Y, b.Size.Z })
		end
		local length = track.Length > 0 and track.Length or family.Length
		local t = 0
		while t <= length do
			for _, playingTrack in playing do
				playingTrack.TimePosition = t
			end
			task.wait()
			task.wait()
			local frameBodies = {}
			for _, b in body do
				table.insert(frameBodies, cf(b.CFrame))
			end
			table.insert(record.Frames, { Handle = cf(tool.Handle.CFrame), Body = frameBodies })
			for _, part in tool:GetDescendants() do
				if part:IsA("BasePart") and part.Name ~= "Handle" and part.Transparency < 1 then
					for _, c in corners(part) do
						for _, b in body do
							if b then
								avatarGap = math.min(avatarGap, boxDistance(b.CFrame, b.Size, c))
							end
						end
					end
				end
			end
			t += 0.03
		end
		for _, playingTrack in playing do
			playingTrack.TimePosition = family.ImpactAt
		end
		task.wait()
		task.wait()
		record.Impact = cf(tool.Handle.CFrame)
		table.insert(records, record)
		local tip = tool:FindFirstChild("Tip", true)
		local tipDist = tip and boxDistance(block.CFrame, block.Size, tip.WorldPosition) or 999
		for _, part in tool:GetDescendants() do
			if part:IsA("BasePart") and part.Name ~= "Handle" then
				for _, c in corners(part) do
					deepest = math.min(deepest, boxDistance(block.CFrame, block.Size, c))
				end
			end
		end
		for _, playingTrack in playing do
			playingTrack:Stop(0)
		end
		table.insert(lines, string.format("T%-2d %-15s %-13s tip %+5.2f  deepest %+5.2f  avatar %+5.2f", tier, info.Name, variant, tipDist, deepest, avatarGap))
	end
end
if POSES then
	return game:GetService("HttpService"):JSONEncode(records)
end
return table.concat(lines, "\n")
