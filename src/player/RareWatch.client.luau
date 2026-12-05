-- Rare rescues are events (docs/GAME_DESIGN.md, "Social and events": "when a Legendary or Mythic block
-- arrives, the whole server is told, and other players can come and watch it break"). The server's
-- "Announce" notice (IceBlockService) carries the plot; over another player's plot holding one, this puts a
-- tall beam in the rarity's colour (Mythic: shifting rainbow) so you can find it from anywhere, until the
-- creature is freed (the "Freed" announce) or MaxSeconds pass. The toast itself is RescueMoment's.
-- And the grand reveal (a Legendary or Mythic rescued: the plot's GrandRarity and GrandAt, IceBlockService): while its
-- owner's reveal plays, everyone else sees a taller, wider beam of gold (Mythic: shifting aurora and rainbow) and bursts
-- of sparks over the plot for RouletteConfig.Grand[rarity].Beacon.Seconds (reduced effects: the beam only).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local EffectsConfig = require(ReplicatedStorage.EffectsConfig)
local IceLooks = require(ReplicatedStorage.IceLooks)
local MapConfig = require(ReplicatedStorage.MapConfig)
local RouletteConfig = require(ReplicatedStorage.RouletteConfig)
local ClientState = require(script.Parent.ClientState)
local Effects = require(script.Parent.Effects)
local GrandReveal = require(script.Parent.GrandReveal)

local SETTINGS = { Height = 90, Width = 6, MaxSeconds = 180 }
local player = Players.LocalPlayer
local beacons = {} -- [plot index] = { part, beam, rarity, endsAt }

local function remove(index: number)
	local beacon = beacons[index]
	if beacon then
		beacon.part:Destroy()
		beacons[index] = nil
	end
end

local function add(index: number, rarity: string)
	remove(index)
	local plots = Workspace:FindFirstChild("Plots")
	local plot = plots and plots:FindFirstChild("Plot" .. index)
	local anchor = plot and plot:FindFirstChild("BlockAnchor", true)
	local base = if anchor and anchor:IsA("BasePart") then anchor.Position else MapConfig.PlotCFrame(index).Position
	local part = Instance.new("Part")
	part.Name = "RareBeacon" .. index
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
	part.Transparency = 1
	part.Size = Vector3.one
	part.CFrame = CFrame.new(base + Vector3.new(0, 24, 0))
	local bottom = Instance.new("Attachment")
	bottom.Parent = part
	local top = Instance.new("Attachment")
	top.Position = Vector3.new(0, SETTINGS.Height, 0)
	top.Parent = part
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = bottom, top
	beam.Color = ColorSequence.new(IceLooks.RarityColors[rarity] or Color3.new(1, 1, 1))
	beam.LightEmission = 1
	beam.FaceCamera = true
	beam.Width0, beam.Width1 = SETTINGS.Width, SETTINGS.Width * 0.4
	beam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.2),
		NumberSequenceKeypoint.new(0.7, 0.6),
		NumberSequenceKeypoint.new(1, 1),
	})
	beam.Parent = part
	part.Parent = Workspace
	beacons[index] = { part = part, beam = beam, rarity = rarity, endsAt = os.clock() + SETTINGS.MaxSeconds }
end

ClientState.Event("Announce", function(payload)
	if type(payload) ~= "table" or type(payload.PlotIndex) ~= "number" then
		return
	end
	if payload.Freed then
		remove(payload.PlotIndex)
	elseif payload.PlotIndex ~= player:GetAttribute("PlotIndex") and IceLooks.RarityColors[payload.Rarity] then
		add(payload.PlotIndex, payload.Rarity)
	end
end)

-- The grand beam over another player's plot: [plot index] = { part, beam, sparks, kind, endsAt, nextBurst }
local grandBeams = {}

local function removeGrand(index: number)
	local entry = grandBeams[index]
	if entry then
		entry.part:Destroy()
		grandBeams[index] = nil
	end
end

local function addGrand(index: number, kind: string, startedAt: number)
	local grand = RouletteConfig.Grand[kind]
	local left = grand.Beacon.Seconds - (Workspace:GetServerTimeNow() - startedAt)
	if left <= 0 then
		return
	end
	removeGrand(index)
	local plots = Workspace:FindFirstChild("Plots")
	local plot = plots and plots:FindFirstChild("Plot" .. index)
	local anchor = plot and plot:FindFirstChild("BlockAnchor", true)
	local base = if anchor and anchor:IsA("BasePart") then anchor.Position else MapConfig.PlotCFrame(index).Position
	local part = Instance.new("Part")
	part.Name = "GrandBeacon" .. index
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
	part.Transparency = 1
	part.Size = Vector3.one
	part.CFrame = CFrame.new(base + Vector3.new(0, 2, 0))
	local bottom = Instance.new("Attachment")
	bottom.Parent = part
	local top = Instance.new("Attachment")
	top.Position = Vector3.new(0, grand.Beacon.Height, 0)
	top.Parent = part
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = bottom, top
	beam.LightEmission, beam.LightInfluence = 0.4, 0 -- (not fully additive: a pale additive beam reads white on a bright sky)
	beam.FaceCamera = true
	beam.Width0, beam.Width1 = grand.Beacon.Width, grand.Beacon.Width * 0.5
	beam.Parent = part
	local sparks = nil
	if not Effects.Reduced() then
		sparks = Instance.new("ParticleEmitter")
		sparks.Name = "GrandSparks"
		sparks.Texture = EffectsConfig.Textures.Sparkle or ""
		sparks.LightEmission, sparks.LightInfluence = 0.5, 0
		sparks.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 3), NumberSequenceKeypoint.new(1, 0) })
		sparks.Lifetime = NumberRange.new(1.2, 2)
		sparks.Speed = NumberRange.new(30, 55)
		sparks.SpreadAngle = Vector2.new(40, 40)
		sparks.Acceleration = Vector3.new(0, -25, 0)
		sparks.EmissionDirection = Enum.NormalId.Top
		sparks.Rate = 0
		sparks.Parent = bottom
	end
	part.Parent = Workspace
	grandBeams[index] = { part = part, beam = beam, sparks = sparks, kind = kind, endsAt = os.clock() + left, nextBurst = 0, seconds = grand.Beacon.Seconds }
end

local function watchPlot(plot: Instance)
	local index = tonumber(string.match(plot.Name, "^Plot(%d+)$"))
	local block = index and plot:WaitForChild("Block", 10)
	if not block then
		return
	end
	block:GetAttributeChangedSignal("GrandAt"):Connect(function()
		local at, kind = block:GetAttribute("GrandAt"), block:GetAttribute("GrandRarity")
		if index ~= player:GetAttribute("PlotIndex") and type(at) == "number" and RouletteConfig.Grand[kind] then
			addGrand(index, kind, at)
		end
	end)
end

task.spawn(function()
	local plots = Workspace:WaitForChild("Plots")
	plots.ChildAdded:Connect(function(plot)
		task.spawn(watchPlot, plot)
	end)
	for _, plot in plots:GetChildren() do
		task.spawn(watchPlot, plot)
	end
end)

RunService.Heartbeat:Connect(function()
	local now = os.clock()
	for index, entry in grandBeams do
		local left = entry.endsAt - now
		if left <= 0 then
			removeGrand(index)
		else
			local colour = GrandReveal.Colour(entry.kind, now, 1)
			entry.beam.Color = ColorSequence.new(colour, GrandReveal.Colour(entry.kind, now, 2))
			local fade = math.clamp(left / 0.8, 0, 1) * math.clamp((entry.seconds - left) / 0.3, 0, 1)
			entry.beam.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1 - 0.9 * fade), NumberSequenceKeypoint.new(0.75, 1 - 0.45 * fade), NumberSequenceKeypoint.new(1, 1),
			})
			if entry.sparks and now >= entry.nextBurst then
				entry.nextBurst = now + 0.9
				entry.sparks.Color = ColorSequence.new(colour)
				entry.sparks:Emit(math.floor(RouletteConfig.Grand[entry.kind].Beacon.Sparks / 3))
			end
		end
	end
	for index, beacon in beacons do
		if now >= beacon.endsAt then
			remove(index)
		elseif beacon.rarity == "Mythic" then
			beacon.beam.Color = ColorSequence.new(Color3.fromHSV((now * 0.15) % 1, 0.75, 1))
		end
	end
end)
