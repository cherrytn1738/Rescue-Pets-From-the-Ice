-- Pets following their owners (docs/GAME_DESIGN.md, "Pets" and "Living with giant pets"): every client draws every
-- player's equipped pets from their EquippedPets attribute (PetService), built at their rarity's size (PetLooks; Golden
-- ones in gold, the same size). Display only: nothing collides, so a pet never pushes or traps anyone.
--  - Where (layout): the Legendary and Mythic pets off to the sides and slightly ahead, never across the camera's view
--    of you or your ice block (your own pets turn with your camera; other players' with them); the smaller ones on an
--    arc behind. Each pet is spaced by its real footprint (wings and tails included) so none overlap, and none stands
--    on or in an ice block. The flying and floating ones (the Frost Wyrm, Blizzard Phoenix and Aurora Kitsune) hover.
--  - Moving: part-built pets play Idle standing and Hop moving (their clips); the big pets move by PetMotion (flap,
--    drift, the Glacier Titan's stomps with a small snow puff on each step, effects on only). Your own pets also hop
--    when you tap and cheer when you free a creature. Standing, the giants turn three quarters to your camera.
--  - Seeing past them (PetFade, every frame): a pet near the camera disappears; one across your view of you or your
--    ice block, or behind an open window, fades to mostly see-through.
--  - Rarity: Legendary pets glow a soft amber with drifting embers; Mythic pets have a slowly shifting rainbow aura
--    and leave sparkles behind them. Reduced effects drops the particles (and the glow light).
--  - Phones: pets further than ANIMATE_DISTANCE from the camera follow but don't animate; other players' big pets
--    beyond FAR_DETAIL switch to their far version (much bigger bricks, a quarter of the triangles or less) and drop
--    their effects, their animation and all glow but the eyes; with reduced effects, other
--    players' pets show only while their owner is within REDUCED_NEAR studs of you (your own always show).
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local CreatureConfig = require(ReplicatedStorage.CreatureConfig)
local EffectsConfig = require(ReplicatedStorage.EffectsConfig)
local PetLooks = require(ReplicatedStorage.Pets.PetLooks)
local PetVariants = require(script.Parent:WaitForChild("PetVariants"))
local ClientState = require(script.Parent:WaitForChild("ClientState"))
local Effects = require(script.Parent:WaitForChild("Effects"))
local PetFade = require(script.Parent:WaitForChild("PetFade"))

local localPlayer = Players.LocalPlayer
local owners = {} -- [player] = { pets = { [uid] = pet }, key = json, order = { uid }, layout = { [uid] = offset } }
local ANIMATE_DISTANCE = 100 -- pets further than this from the camera aren't animated
local FAR_DETAIL = 80 -- other players' big pets further than this: no effects, no animation, only the eyes glow
local REDUCED_NEAR = 60 -- reduced effects: other players' pets show only within this many studs of you
local BLOCK_CLEARANCE = 1.5 -- studs between a pet and an ice block's ring
local FAR_EVERY = 3 -- other players further than FAR_DETAIL from the camera: their pets update every 3rd frame
local MOVE_EPSILON = 0.005 -- studs: a pet that moved less than this (and didn't turn) isn't moved again
local TEX = EffectsConfig.Textures

-- ---------------------------------------------------------------- the rarity effects (Legendary, Mythic)

local function addEffects(pet, rarity: string)
	local anchor = pet.model:FindFirstChild("B_body") or pet.model.PrimaryPart
	if not anchor then
		return
	end
	local size = pet.size
	local at = Instance.new("Attachment")
	at.Name = "RarityFX"
	at.Position = if anchor.Name == "B_body" then Vector3.zero else Vector3.new(0, size * 0.45, 0)
	at.Parent = anchor
	local fx = { at }
	if rarity == "Legendary" then
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 190, 90)
		light.Brightness = 0.9
		light.Range = size * 1.3
		light.Shadows = false
		light.Parent = at
		local embers = Instance.new("ParticleEmitter")
		embers.Name = "Embers"
		embers.Texture = TEX.Ember or ""
		embers.Color = ColorSequence.new(Color3.fromRGB(255, 214, 120), Color3.fromRGB(255, 140, 50))
		embers.LightEmission = 1
		embers.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.05), NumberSequenceKeypoint.new(1, 0) })
		embers.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
		embers.Lifetime = NumberRange.new(1.4, 2.4)
		embers.Rate = 7
		embers.Speed = NumberRange.new(size * 0.15, size * 0.3)
		embers.SpreadAngle = Vector2.new(180, 180)
		embers.Acceleration = Vector3.new(0, size * 0.25, 0)
		embers.Parent = at
		pet.light, pet.emitters = light, { embers }
	elseif rarity == "Mythic" then
		local aura = Instance.new("ParticleEmitter")
		aura.Name = "Aura"
		aura.Texture = TEX.SoftGlow or ""
		aura.LightEmission = 0.8
		aura.LockedToPart = true
		aura.Size = NumberSequence.new(size * 0.75)
		aura.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.72), NumberSequenceKeypoint.new(0.7, 0.72), NumberSequenceKeypoint.new(1, 1) })
		aura.Lifetime = NumberRange.new(2.5)
		aura.Rate = 1.2
		aura.Speed = NumberRange.new(0)
		aura.Rotation = NumberRange.new(0, 360)
		aura.RotSpeed = NumberRange.new(-20, 20)
		aura.Parent = at
		local trail = Instance.new("ParticleEmitter")
		trail.Name = "Sparkles"
		trail.Texture = TEX.Sparkle or ""
		trail.LightEmission = 1
		trail.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.06), NumberSequenceKeypoint.new(1, 0) })
		trail.Lifetime = NumberRange.new(0.8, 1.4)
		trail.Rate = 6
		trail.Speed = NumberRange.new(0, size * 0.05)
		trail.SpreadAngle = Vector2.new(180, 180)
		trail.Parent = at
		pet.emitters = { aura, trail }
		pet.rainbow = true
	end
	pet.fx = fx
end

-- Effects on or off (reduced effects, far away), and the Mythic aura's colour sliding round the rainbow.
local function updateEffects(pet, on: boolean, moving: boolean, now: number)
	-- the variant's look: its colours cycling (Aurora, Prismatic) while it's near and shown; its particles with the rest
	-- (others' at half rate)
	local variant = pet.variant
	if variant then
		if on and now - (pet.variantAt or 0) > 0.05 then
			pet.variantAt = now
			variant.Step(now)
		end
		if pet.variantOn ~= on then
			pet.variantOn = on
			for _, e in variant.emitters do
				e.Enabled = on
				e.Rate = (e:GetAttribute("BaseRate") or e.Rate) * (if pet.mine then 1 else 0.5)
				if not on then
					e:Clear()
				end
			end
			if variant.light then
				variant.light.Enabled = on
			end
		end
	end
	if pet.fxOn ~= on then
		pet.fxOn = on
		for _, e in pet.emitters or {} do
			e.Enabled = on
			if not on then
				e:Clear() -- (the Mythic aura is locked to the pet: it would hang on for seconds over a faded pet)
			end
		end
		if pet.light then
			pet.light.Enabled = on
		end
	end
	if on and pet.rainbow and pet.emitters then
		if now - (pet.hueAt or 0) > 0.15 then
			pet.hueAt = now
			local h = (now * 0.05) % 1
			local a = Color3.fromHSV(h, 0.55, 1)
			local b = Color3.fromHSV((h + 0.33) % 1, 0.55, 1)
			pet.emitters[1].Color = ColorSequence.new(a, b)
			pet.emitters[2].Color = ColorSequence.new(b, Color3.new(1, 1, 1))
			pet.emitters[2].Rate = if moving then 14 else 4
		end
	end
end

-- ---------------------------------------------------------------- the Titan's steps

local function stepPuff(position: Vector3, size: number)
	for i = 1, 4 do
		local a = i * math.pi / 2 + math.random()
		Effects.Debris({
			Size = Vector3.one * (0.25 + math.random() * 0.25) * size / 6,
			CFrame = CFrame.new(position + Vector3.new(math.cos(a), 0.2, math.sin(a)) * size * 0.06),
			Color = Color3.fromRGB(240, 250, 255),
			Material = Enum.Material.Snow,
			Velocity = Vector3.new(math.cos(a) * 5, 3 + math.random() * 3, math.sin(a) * 5),
			Life = 0.6,
		})
	end
end

-- ---------------------------------------------------------------- building pets

local function clear(state)
	for _, pet in state.pets do
		pet.model:Destroy() -- (also a model hidden out of the world: reduced effects)
	end
	table.clear(state.pets)
end

-- How far the pet reaches from its pivot across the ground (at any turn), and its lowest and highest points above the
-- pivot, from its parts' boxes (wings and tails included; a little extra for flapping and swishing).
local CORNERS = {
	Vector3.new(1, 1, 1), Vector3.new(1, 1, -1), Vector3.new(1, -1, 1), Vector3.new(1, -1, -1),
	Vector3.new(-1, 1, 1), Vector3.new(-1, 1, -1), Vector3.new(-1, -1, 1), Vector3.new(-1, -1, -1),
}
local function footprint(model: Model): (number, number, number)
	local pivot = model:GetPivot()
	local reach, low, high = 0.5, math.huge, -math.huge
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and (part.Transparency < 1 or part:GetAttribute("Set") == "Far") then
			local half = part.Size / 2
			for _, corner in CORNERS do
				local p = pivot:PointToObjectSpace(part.CFrame * (half * corner))
				reach = math.max(reach, math.sqrt(p.X * p.X + p.Z * p.Z))
				low, high = math.min(low, p.Y), math.max(high, p.Y)
			end
		end
	end
	if low > high then
		low, high = 0, 1
	end
	local extra = (high - low) * 0.04
	return reach + extra, low - extra, high + extra
end

local function newPet(owner: Player, entry)
	local root = owner.Character and owner.Character:FindFirstChild("HumanoidRootPart")
	local start = if root then root.CFrame * CFrame.new(0, -2.8, 6) else CFrame.new(0, -500, 0)
	local model = PetLooks.Build(entry.CreatureId, start, PetVariants.BuildLook(entry.Variant, entry.Golden),
		{ Strip = true, KeepTwin = PetVariants.KeepsTwin(entry.Variant) and not entry.Golden }) -- (Frosted: a giant's shell)
	if not model then
		return nil
	end
	-- its variant's look (before its parts are listed: a halo or a frost aura fades with the rest)
	local variant = PetVariants.Apply(model, entry.CreatureId, entry.Variant, CreatureConfig.PetSize(entry.CreatureId))
	model.Name = "Pet_" .. owner.Name .. "_" .. entry.CreatureId
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
		end
	end
	model.Parent = Effects.Folder()
	local creature = CreatureConfig.Get(entry.CreatureId)
	local reach, low, high = footprint(model)
	local pet = {
		model = model,
		creatureId = entry.CreatureId,
		size = CreatureConfig.PetSize(entry.CreatureId),
		radius = reach, -- its footprint round its pivot, at any turn: wings and tails included
		sphereY = (low + high) / 2, -- a sphere round all of it (PetFade's quick test), from its pivot
		sphereRadius = math.sqrt(reach * reach + ((high - low) / 2) ^ 2),
		flying = model:GetAttribute("Flying") == true,
		big = model:GetAttribute("MeshPet") == true,
		giant = creature ~= nil and (creature.Rarity == "Legendary" or creature.Rarity == "Mythic"),
		animator = PetLooks.Animator(model, entry.CreatureId),
		clip = "Idle",
		oneShotUntil = 0,
		at = start,
		fade = 0,
		parts = {},
		glowParts = {},
		nearParts = {},
		farParts = {},
		variant = variant,
		mine = owner == localPlayer,
	}
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and (part.Transparency < 1 or part:GetAttribute("Set") == "Far") then
			table.insert(pet.parts, part)
			local set = part:GetAttribute("Set")
			if set == "Glow" and part:GetAttribute("GlowKey") ~= "Eye" then
				table.insert(pet.glowParts, part)
			elseif set == "Far" then
				table.insert(pet.farParts, part)
			elseif set == "Normal" or part:GetAttribute("FrostShell") then
				table.insert(pet.nearParts, part)
			end
		end
	end
	if #pet.nearParts == 0 then
		-- a Golden giant shows its gold twin up close: its far version (in the normal colours) would draw on top of it,
		-- so it keeps the gold one at any distance
		table.clear(pet.farParts)
	end
	if pet.animator then
		pet.animator:Play("Idle", true, 0)
		pet.animator.Time = math.random() * 2
		if pet.animator.Profile == "Titan" then
			pet.animator.OnStep = function(side)
				local foot = model:FindFirstChild("B_leg" .. side)
				if foot and pet.near and not Effects.Reduced() then
					stepPuff(Vector3.new(foot.Position.X, pet.at.Position.Y, foot.Position.Z), pet.size)
				end
			end
		end
	end
	if pet.giant then
		addEffects(pet, (creature :: any).Rarity)
	end
	return pet
end

-- ---------------------------------------------------------------- where each pet goes

-- The layout works in its owner's frame: the owner at the origin, +z behind (towards the camera for your own pets),
-- x to the side, in studs on the ground. Every pet is a circle round its pivot big enough for it at any turn (its
-- footprint: wings and tails included), and no two circles overlap.
--  - Legendary and Mythic pets go off to the sides, slightly ahead, never across the line from the camera to you or to
--    your ice block (other players' pets: never across the line through them front to back).
--  - The smaller pets go on an arc behind (your own: either side of the camera's line to you, not on it).
--  - Nobody stands on or in an ice block (each block nearby is a circle out to its ring).
local OWNER_RADIUS = 1.5
local GAP = 0.75 -- studs between two pets
local LINE_CLEARANCE = 1.5 -- studs between a giant and a line of sight
local SMALL_CLEARANCE = 0.4 -- ...and a smaller pet (your own: they sit in a V behind you, the middle left clear)
local CAMERA_BACK = 40 -- studs: the camera's view of you is kept clear this far back
local GIANT_ANGLES = { 75, 90, 60, 105, 45, 120, 135 } -- degrees from straight ahead, the first free one wins

local function distanceToSegment(px: number, pz: number, ax: number, az: number, bx: number, bz: number): number
	local dx, dz = bx - ax, bz - az
	local len2 = dx * dx + dz * dz
	local t = if len2 > 1e-6 then math.clamp(((px - ax) * dx + (pz - az) * dz) / len2, 0, 1) else 0
	local cx, cz = ax + dx * t - px, az + dz * t - pz
	return math.sqrt(cx * cx + cz * cz)
end

-- context: { obstacles = { {x, z, r} } (ice blocks), lines = { {ax, az, bx, bz} } (your own pets: the
-- camera's lines to you and your ice) or nil (other players' pets: the line through them front to back) }
local function spotIsFree(x: number, z: number, r: number, placed, context, giant: boolean): boolean
	for _, other in placed do
		local dx, dz = x - other[1], z - other[2]
		if dx * dx + dz * dz < (r + other[3] + GAP) ^ 2 then
			return false
		end
	end
	for _, o in context.obstacles do
		local dx, dz = x - o[1], z - o[2]
		if dx * dx + dz * dz < (r + o[3]) ^ 2 then
			return false
		end
	end
	if context.lines then -- (your own pets: the giants well clear of the camera's lines, the small ones just clear)
		local clearance = if giant then LINE_CLEARANCE else SMALL_CLEARANCE
		for _, line in context.lines do
			if distanceToSegment(x, z, line[1], line[2], line[3], line[4]) < r + clearance then
				return false
			end
		end
	elseif giant and math.abs(x) < r + LINE_CLEARANCE then
		return false
	end
	return true
end

-- Every spot a pet may take, best first (giants: off to the sides, slightly ahead; the rest: an arc behind).
local function candidates(pet, preferSide: number)
	local list = {}
	local r = pet.radius
	if pet.giant then
		for ring = 0, 40 do
			local distance = OWNER_RADIUS + GAP + r + ring * 1.25
			for _, degrees in GIANT_ANGLES do
				local a = math.rad(degrees)
				for _, side in { preferSide, -preferSide } do
					table.insert(list, Vector3.new(side * math.sin(a) * distance, 0, -math.cos(a) * distance))
				end
			end
		end
	else
		for ring = 0, 30 do
			local distance = 3 + r + ring * 1.25
			for k = 0, 16 do
				local a = math.rad(math.ceil(k / 2) * 11 * (if k % 2 == 0 then 1 else -1))
				table.insert(list, Vector3.new(math.sin(a) * distance, 0, math.cos(a) * distance))
			end
		end
	end
	return list
end

-- Would a pet gliding from a to b pass through another pet (or its owner)?
local function pathIsClear(a: Vector3, b: Vector3, r: number, others): boolean
	for _, o in others do
		if distanceToSegment(o[1], o[2], a.X, a.Z, b.X, b.Z) < r + o[3] then
			return false
		end
	end
	return true
end

-- A free spot for a pet: the best one (from scratch), or the free one nearest where it is now (it had to move).
local function findSpot(pet, placed, context, preferSide: number, near: Vector3?): Vector3?
	local best, bestDistance = nil, math.huge
	for _, spot in candidates(pet, preferSide) do
		if spotIsFree(spot.X, spot.Z, pet.radius, placed, context, pet.giant) then
			if not near then
				return spot
			end
			local d = (spot - near).Magnitude
			if d < bestDistance then
				best, bestDistance = spot, d
			end
		end
	end
	return best
end

-- Lays the pets out. From scratch when the pets change (state.fresh); otherwise a pet keeps its spot while it's still
-- free and only a pet whose spot is now taken (an ice block came near) moves, to the nearest free spot, so the group
-- doesn't shuffle. Then one pet at a time may glide to a free spot on its own side clearly closer in, when nothing is
-- in its way, so the group closes up again once the way is clear.
local function layout(state, context)
	local fresh = state.fresh
	state.fresh = false
	local giants, small = {}, {}
	for _, uid in state.order do
		local pet = state.pets[uid]
		if pet then
			table.insert(if pet.giant then giants else small, pet)
		end
	end
	local bySize = function(a, b)
		return a.radius < b.radius
	end
	table.sort(giants, bySize)
	table.sort(small, bySize)
	local all = table.clone(giants)
	table.move(small, 1, #small, #all + 1, all)
	local placed = { { 0, 0, OWNER_RADIUS } }
	local left = 0
	for _, pet in all do
		local keep = not fresh and pet.offset and spotIsFree(pet.offset.X, pet.offset.Z, pet.radius, placed, context, pet.giant)
		if not keep then
			local side = if pet.offset and not fresh then (if pet.offset.X < 0 then -1 else 1) elseif left <= 0 then -1 else 1
			pet.offset = findSpot(pet, placed, context, side, if fresh then nil else pet.offset)
				or Vector3.new(side * (OWNER_RADIUS + pet.radius + 50 + #placed * 20), 0, 0)
		end
		if pet.giant then
			left += if pet.offset.X < 0 then 1 else -1
		end
		table.insert(placed, { pet.offset.X, pet.offset.Z, pet.radius })
	end
	if fresh then
		return
	end
	-- closing up: the first pet with a free spot on its side at least 3 studs nearer, and a clear way there, moves
	for index, pet in all do
		local others = { { 0, 0, OWNER_RADIUS } }
		for k, other in all do
			if k ~= index then
				table.insert(others, { other.offset.X, other.offset.Z, other.radius })
			end
		end
		local side = if pet.offset.X < 0 then -1 else 1
		for _, spot in candidates(pet, side) do
			if spot.Magnitude >= pet.offset.Magnitude - 3 then
				break -- (candidates come nearest first)
			end
			if (spot.X < 0) == (side < 0) and spotIsFree(spot.X, spot.Z, pet.radius, others, context, pet.giant)
				and pathIsClear(pet.offset, spot, pet.radius, others) then
				pet.offset = spot
				return
			end
		end
	end
end

local function refresh(owner: Player)
	local state = owners[owner]
	if not state then
		state = { pets = {}, key = nil, order = {} }
		owners[owner] = state
	end
	local text = owner:GetAttribute("EquippedPets") or "[]"
	if text == state.key then
		return
	end
	state.key = text
	local ok, list = pcall(HttpService.JSONDecode, HttpService, text)
	if not ok or type(list) ~= "table" then
		list = {}
	end
	local keep = {}
	state.order = {}
	for _, entry in list do
		if type(entry) == "table" and type(entry.Uid) == "string" and type(entry.CreatureId) == "string" then
			keep[entry.Uid] = true
			table.insert(state.order, entry.Uid)
			if not state.pets[entry.Uid] then
				state.pets[entry.Uid] = newPet(owner, entry)
			end
		end
	end
	for uid, pet in state.pets do
		if not keep[uid] then
			pet.model:Destroy()
			state.pets[uid] = nil
		end
	end
	state.layoutAt = -10 -- (laid out again from scratch on the next frame)
	state.fresh = true
end

local function watch(owner: Player)
	owner:GetAttributeChangedSignal("EquippedPets"):Connect(function()
		refresh(owner)
	end)
	refresh(owner)
end

-- A one-shot clip on your own pets (Hop on a tap, Cheer on a rescue), then back to walking/idling.
local function oneShot(clip: string, seconds: number)
	local state = owners[localPlayer]
	if not state then
		return
	end
	for _, pet in state.pets do
		if pet.animator and os.clock() >= pet.oneShotUntil then
			pet.animator:Play(clip, false, 0.08)
			pet.clip = clip
			pet.oneShotUntil = os.clock() + seconds
		end
	end
end

Players.PlayerAdded:Connect(watch)
for _, owner in Players:GetPlayers() do
	watch(owner)
end
Players.PlayerRemoving:Connect(function(owner)
	local state = owners[owner]
	if state then
		clear(state)
		owners[owner] = nil
	end
end)

-- ---------------------------------------------------------------- Studio: a crowd for performance tests

-- StudioCrowd (a number, set on the CLIENT; Studio only, never saved): that many stand-in players, each a copy of your
-- avatar (its Santa hat too) with your equipped pets following it through everything above (layout, detail by
-- distance, effects, fades, hats). StudioCrowdAt "Plaza" (the default) stands them in a ring round the plaza's middle;
-- "Plots" at the tapping spot of the other plots, in order (fill them first with the debug menu's dummy plots). For
-- measuring a busy server on one client (tools/studio/busy_server_perf.luau): a real 8-player test runs 8 Studio windows,
-- whose own load swamps the numbers.
if RunService:IsStudio() then
	local MapConfig = require(ReplicatedStorage.MapConfig)
	local crowd = {}
	local function clearCrowd()
		for _, standIn in crowd do
			local state = owners[standIn]
			if state then
				clear(state)
				owners[standIn] = nil
			end
			standIn.Character:Destroy()
		end
		table.clear(crowd)
	end
	local function buildCrowd()
		clearCrowd()
		local count = Workspace:GetAttribute("StudioCrowd")
		local character = localPlayer.Character
		if type(count) ~= "number" or count < 1 or not character then
			return
		end
		local onPlots = Workspace:GetAttribute("StudioCrowdAt") == "Plots"
		local myPlot = localPlayer:GetAttribute("PlotIndex")
		local equipped = localPlayer:GetAttribute("EquippedPets")
		local plotIndex = 0
		character.Archivable = true
		for index = 1, math.min(count, 20) do
			local copy = character:Clone()
			for _, item in copy:GetDescendants() do
				if item:IsA("BaseScript") or item:IsA("ForceField") then
					item:Destroy()
				end
			end
			local frame, plot
			if onPlots then
				repeat
					plotIndex += 1
				until plotIndex ~= myPlot
				if plotIndex > MapConfig.PlotCount then
					copy:Destroy()
					break
				end
				plot = plotIndex
				frame = CFrame.lookAt(MapConfig.PlotPoint(plot, MapConfig.TapSpot.X, MapConfig.TapSpot.Z, 4), MapConfig.PlotPoint(plot, 0, 0, 4))
			else
				local angle = index / count * math.pi * 2
				local at = Vector3.new(math.cos(angle) * 30, 4, math.sin(angle) * 30)
				frame = CFrame.lookAt(at, Vector3.new(0, 4, 0))
			end
			copy.Name = "StudioCrowd" .. index
			-- (the debug action "Stand-in crowd: lend it tools 14-18": each stand-in holds the next of them)
			local lent = ReplicatedStorage:FindFirstChild("StudioCrowdTools")
			local tools = if lent then lent:GetChildren() else {}
			local hand = copy:FindFirstChild("RightHand")
			local gripAt = hand and hand:FindFirstChild("RightGripAttachment")
			if #tools > 0 and gripAt then
				local held = copy:FindFirstChild("IceTool")
				if held then
					held:Destroy()
				end
				local oldGrip = hand:FindFirstChild("RightGrip")
				if oldGrip then
					oldGrip:Destroy()
				end
				local tool = tools[(index - 1) % #tools + 1]:Clone()
				tool.Name = "IceTool"
				local handle = tool:FindFirstChild("Handle")
				if handle then
					local weld = Instance.new("Weld")
					weld.Name = "RightGrip"
					weld.Part0, weld.Part1 = hand, handle
					weld.C0 = gripAt.CFrame
					weld.C1 = tool.Grip
					weld.Parent = hand
				end
				tool.Parent = copy
			end
			copy:PivotTo(frame)
			local root = copy:FindFirstChild("HumanoidRootPart")
			if root then
				root.Anchored = true
			end
			copy.Parent = Workspace
			local standIn = { Name = copy.Name, UserId = -2000 - index, Character = copy }
			function standIn.GetAttribute(_, key)
				if key == "EquippedPets" then
					return equipped
				elseif key == "PlotIndex" then
					return plot
				end
				return nil
			end
			table.insert(crowd, standIn)
			refresh(standIn :: any)
		end
	end
	Workspace:GetAttributeChangedSignal("StudioCrowd"):Connect(buildCrowd)
	Workspace:GetAttributeChangedSignal("StudioCrowdAt"):Connect(buildCrowd)
end

UserInputService.InputBegan:Connect(function(input, processed)
	if not processed and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
		if math.random() < 0.5 then
			oneShot("Hop", 0.8)
		end
	end
end)
ClientState.Event("Rescue", function()
	oneShot("Cheer", 1.4)
end)

-- ---------------------------------------------------------------- what pets must keep clear of

-- The ice blocks (each client draws them: ClientIce.IceView<plot>.IceBlock), refreshed now and then.
local blocks, blocksAt, myBlock, blockOfPlot = {}, -10, nil, {}
local function refreshBlocks(now: number)
	if now - blocksAt < 2 then
		return
	end
	blocksAt = now
	table.clear(blocks)
	table.clear(blockOfPlot)
	myBlock = nil
	local folder = Workspace:FindFirstChild("ClientIce")
	local mine = localPlayer:GetAttribute("PlotIndex")
	for _, view in (if folder then folder:GetChildren() else {}) do
		local block = view:FindFirstChild("IceBlock")
		if block and block:IsA("BasePart") then
			-- (pets keep about 4 studs clear of each face: the ring round the ice and the striking spot)
			table.insert(blocks, { centre = block.Position, reach = math.max(block.Size.X, block.Size.Z) * 0.72 + 4 })
			blockOfPlot[string.sub(view.Name, 8)] = block
			if view.Name == "IceView" .. tostring(mine) then
				myBlock = block
			end
		end
	end
end

-- The plaza's props (the boards, the codes kiosk, the chests, the snow garden's pines and drifts, the lamps, the
-- Christmas tree, candy canes and presents, the showcase tower and its sign, the pond's cocoa stand, benches and
-- snowman), as circles on the ground, gathered now and then (an event switched on or off adds or removes some). A
-- pet's spot keeps clear of them like an ice block, so a giant never stands inside a pine or a board. A model wider
-- than PROP_SPLIT is a group: its parts count one by one. (The plots' walls, gates and stations need none: the layout
-- keeps the pets beside you, inside the plot.)
local PROP_FOLDERS = {
	{ "Plaza" },
	{ "Christmas", "Plaza" },
	{ "Showcase" },
	{ "Lamps" },
	{ "WorldDressing", "Scenes", "PondSide" },
}
local PROP_SPLIT = 40 -- studs
local PROP_LOW = 1.5 -- studs: anything lower (paths, the ground, flat ice) isn't in a pet's way
local PROP_NEAR = 60 -- studs from the group's middle: only props this near are in the layout (a giant's spots reach ~55)
local PROP_CLEARANCE = 0.5 -- studs between a pet and a prop
local props, propsAt = {}, -10
local function addProp(item: Instance)
	local centre, size
	if item:IsA("Model") then
		local ok, frame, extents = pcall(item.GetBoundingBox, item)
		if not ok or extents.Magnitude < 0.1 then
			return
		end
		centre, size = frame.Position, extents
	elseif item:IsA("BasePart") then
		if item.Transparency >= 1 and not item.CanCollide then
			return
		end
		centre, size = item.Position, item.Size
	else
		for _, child in item:GetChildren() do
			addProp(child)
		end
		return
	end
	if math.max(size.X, size.Z) > PROP_SPLIT then
		for _, child in item:GetChildren() do
			addProp(child)
		end
	elseif size.Y >= PROP_LOW then
		table.insert(props, { centre = centre, reach = math.max(size.X, size.Z) / 2 })
	end
end
local function refreshProps(now: number)
	if now - propsAt < 5 then
		return
	end
	propsAt = now
	table.clear(props)
	for _, path in PROP_FOLDERS do
		local item: Instance? = Workspace
		for _, name in path do
			item = item and item:FindFirstChild(name)
		end
		if item then
			addProp(item)
		end
	end
end

-- A target spot moved out of any ice block's reach (a safety net between layouts: a pet never stands on or in the ice).
local function clearOfBlocks(target: Vector3, radius: number): Vector3
	for _, b in blocks do
		local flat = Vector3.new(target.X - b.centre.X, 0, target.Z - b.centre.Z)
		local need = b.reach + radius + BLOCK_CLEARANCE
		if flat.Magnitude < need then
			local dir = if flat.Magnitude > 0.01 then flat.Unit else Vector3.zAxis
			local out = b.centre + dir * need
			target = Vector3.new(out.X, target.Y, out.Z)
		end
	end
	return target
end

-- ---------------------------------------------------------------- the owner's frame

-- The layout turns with the camera for your own pets (it faces the way from the camera to you, so the giants stay at
-- the sides of what you see, however you turn it) and for everyone else's with the owner (at their ice block: towards it, as their camera most likely is); it
-- turns only once it's more than TURN_AFTER off, then smoothly, so the pets don't swing round with every little move.
local TURN_AFTER = math.rad(30)
local TURN_SPEED = math.rad(120) -- per second
local FOLLOW_RATE = 6 -- how quickly the group catches up with its owner (the whole group moves together)
local SPOT_RATE = 4 -- how quickly a pet glides to a new spot in the group
local RELAYOUT = 0.3 -- seconds between layouts (at once when the pets change)
local BLOCK_LINE = 45 -- your ice block within this many studs: keep the giants off the camera's view of it too
local AT_BLOCK = 30 -- studs out from the ice block's side: another player is at their block (their group faces it)
local LEAVE_BLOCK = 36 -- (and leaves it only beyond this, so it doesn't flicker between the two)

local function yawOf(v: Vector3): number?
	if v.X * v.X + v.Z * v.Z < 1e-4 then
		return nil
	end
	return math.atan2(-v.X, -v.Z)
end

local function wrap(a: number): number
	return (a + math.pi) % (2 * math.pi) - math.pi
end

local function turnFrame(state, want: number?, dt: number)
	if not want then
		return
	end
	if not state.yaw then
		state.yaw = want
		return
	end
	local diff = wrap(want - state.yaw)
	if state.turning or math.abs(diff) > TURN_AFTER then
		state.turning = math.abs(diff) > math.rad(3)
		state.yaw = wrap(state.yaw + math.clamp(diff, -TURN_SPEED * dt, TURN_SPEED * dt))
	end
end

-- What the layout keeps clear of, in the owner's frame: every ice block nearby, and (your own pets) the camera's lines
-- to you and to your ice block.
local function layoutContext(frame: CFrame, isMine: boolean, camera: Camera)
	local context = { obstacles = {}, lines = nil }
	local origin = frame.Position
	for _, b in blocks do
		local p = frame:PointToObjectSpace(Vector3.new(b.centre.X, origin.Y, b.centre.Z))
		if p.Magnitude < b.reach + 80 then
			table.insert(context.obstacles, { p.X, p.Z, b.reach + BLOCK_CLEARANCE })
		end
	end
	for _, prop in props do
		local p = frame:PointToObjectSpace(Vector3.new(prop.centre.X, origin.Y, prop.centre.Z))
		if p.Magnitude < prop.reach + PROP_NEAR then
			table.insert(context.obstacles, { p.X, p.Z, prop.reach + PROP_CLEARANCE })
		end
	end
	if isMine then
		-- the camera's view, as the frame sees it: from straight behind (the frame turns after the camera), at least
		-- CAMERA_BACK long, so zooming in and out of the usual range never moves a pet
		local eye = camera.CFrame.Position
		local back = math.max(CAMERA_BACK, Vector3.new(eye.X - origin.X, 0, eye.Z - origin.Z).Magnitude)
		context.lines = { { 0, back, 0, 0 } }
		if myBlock and (myBlock.Position - origin).Magnitude < BLOCK_LINE then
			local b = frame:PointToObjectSpace(myBlock.Position)
			table.insert(context.lines, { 0, back, b.X, b.Z })
		end
	end
	return context
end

-- ---------------------------------------------------------------- every frame

RunService.RenderStepped:Connect(function(dt)
	local camera = Workspace.CurrentCamera
	local now = os.clock()
	local reduced = Effects.Reduced()
	local myCharacter = localPlayer.Character
	local myRoot = myCharacter and myCharacter:FindFirstChild("HumanoidRootPart")
	refreshBlocks(now)
	refreshProps(now)
	PetFade.Frame(camera)
	-- (every pet that moved this frame, moved together at the end: a pet is an anchored root with its parts welded on,
	-- and moving them one model at a time was most of this script's time in a busy server)
	local moveParts, moveFrames = {}, {}
	for owner, state in owners do
		local character = owner.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not root or not humanoid then
			continue
		end
		-- reduced effects: someone else's pets only while they're near you
		local hidden = reduced and owner ~= localPlayer
			and (not myRoot or (root.Position - (myRoot :: BasePart).Position).Magnitude > REDUCED_NEAR)
		for _, pet in state.pets do
			local parent = if hidden then nil else Effects.Folder()
			if pet.model.Parent ~= parent then
				pet.model.Parent = parent
			end
		end
		if hidden then
			continue
		end
		local isMine = owner == localPlayer
		local ownerDistance = (root.Position - camera.CFrame.Position).Magnitude
		-- another player far from your camera: their pets update every FAR_EVERY frames, with the time since (they're
		-- small on screen, and on a phone in a busy server every far pet every frame adds up)
		local stepDt = dt
		if not isMine and ownerDistance > FAR_DETAIL then
			state.farDt = (state.farDt or 0) + dt
			state.farFrame = ((state.farFrame or 0) + 1) % FAR_EVERY
			if state.farFrame ~= 0 then
				continue
			end
			stepDt, state.farDt = state.farDt, 0
		else
			state.farDt = 0
		end
		local moving = root.AssemblyLinearVelocity.Magnitude > 2
		local flatLook = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
		if flatLook.Magnitude < 1e-3 then
			flatLook = Vector3.zAxis
		end
		flatLook = flatLook.Unit
		-- the group: its middle trails the owner a little, and it turns as one (so no two pets ever cross)
		local ownBlock = blockOfPlot[tostring(owner:GetAttribute("PlotIndex"))]
		local toBlock = if ownBlock then Vector3.new(ownBlock.Position.X - root.Position.X, 0, ownBlock.Position.Z - root.Position.Z) else nil
		local atBlock = false
		if toBlock then
			local half = math.max(ownBlock.Size.X, ownBlock.Size.Z) / 2
			atBlock = toBlock.Magnitude < half + (if state.atBlock then LEAVE_BLOCK else AT_BLOCK)
		end
		state.atBlock = atBlock
		local wantYaw
		if isMine then
			-- (from the camera to you: the same as the way it looks in play, and right for a camera looking past you; in
			-- first person, the way it looks)
			local fromCamera = root.Position - camera.CFrame.Position
			wantYaw = if Vector3.new(fromCamera.X, 0, fromCamera.Z).Magnitude > 2 then yawOf(fromCamera) else yawOf(camera.CFrame.LookVector)
		else
			wantYaw = if atBlock then yawOf(toBlock :: Vector3) else yawOf(flatLook)
		end
		turnFrame(state, wantYaw, stepDt)
		state.wantYaw = wantYaw or state.wantYaw
		local origin = state.origin or root.Position
		if (root.Position - origin).Magnitude > 60 then
			origin = root.Position -- teleported owner: catch up at once
		else
			origin = origin:Lerp(root.Position, math.min(1, stepDt * FOLLOW_RATE))
		end
		state.origin = origin
		local ground = origin.Y - humanoid.HipHeight - root.Size.Y / 2
		local frame = CFrame.new(origin) * CFrame.Angles(0, state.yaw or 0, 0)
		if now - (state.layoutAt or -10) > RELAYOUT then
			state.layoutAt = now
			-- (laid out for where the group is turning to, so a turn and a move happen together)
			local yaw = if state.turning then state.wantYaw else state.yaw
			layout(state, layoutContext(CFrame.new(root.Position) * CFrame.Angles(0, yaw or 0, 0), isMine, camera))
		end
		local facingSpot = (frame * CFrame.new(0, 0, 8)).Position -- (behind the owner: towards your camera)
		for _, uid in state.order do
			local pet = state.pets[uid]
			if not pet then
				continue
			end
			-- its spot (the giants at the sides, the rest behind), gliding there in the group; clear of the ice; flyers
			-- hover
			local goal = pet.offset or Vector3.new(0, 0, 6)
			pet.spot = if pet.spot then pet.spot:Lerp(goal, math.min(1, stepDt * SPOT_RATE)) else goal
			local target = clearOfBlocks((frame * CFrame.new(pet.spot)).Position, pet.radius)
			local hover = if pet.flying then pet.size * 0.22 + 1 else 0
			local nextPos = Vector3.new(target.X, ground + hover, target.Z)
			-- facing: moving, the way the owner goes; standing, the small pets look at the owner and the giants turn
			-- three quarters towards the camera's side, so you see their faces
			local lookAt = if moving then nextPos + flatLook * 4 elseif pet.giant then facingSpot else root.Position
			lookAt = Vector3.new(lookAt.X, nextPos.Y, lookAt.Z)
			local turned = if (lookAt - nextPos).Magnitude > 0.1 then CFrame.lookAt(nextPos, lookAt).Rotation else pet.at.Rotation
			pet.at = CFrame.new(nextPos) * pet.at.Rotation:Lerp(turned, math.min(1, stepDt * 6))
			-- moved only when it moved (a standing group settles and costs nothing), with the others at the end
			local last = pet.movedTo
			if not last or (last.Position - pet.at.Position).Magnitude > MOVE_EPSILON or last.LookVector:Dot(pet.at.LookVector) < 0.99999 then
				pet.movedTo = pet.at
				local pivotRoot = pet.model.PrimaryPart
				if pivotRoot then
					table.insert(moveParts, pivotRoot)
					table.insert(moveFrames, pet.at * pivotRoot.PivotOffset:Inverse())
				else
					pet.model:PivotTo(pet.at)
				end
			end
			-- detail by distance (other players' big pets drop theirs far away)
			local distance = (nextPos - camera.CFrame.Position).Magnitude
			local farDetail = pet.big and not isMine and distance > FAR_DETAIL
			pet.near = not farDetail and distance < FAR_DETAIL
			if pet.farDetail ~= farDetail then
				pet.farDetail = farDetail
				for _, part in pet.glowParts do
					part.Transparency = if farDetail then 1 else 0
				end
				if #pet.farParts > 0 then -- (the far version: a fraction of the triangles)
					for _, part in pet.nearParts do
						part.Transparency = if farDetail then 1 else (part:GetAttribute("ShownTransparency") or 0)
					end
					for _, part in pet.farParts do
						part.Transparency = if farDetail then 0 else 1
					end
				end
			end
			-- in the way: gone near the camera, see-through across your view of you or your ice, or behind a window
			local want = PetFade.Want(pet.parts, nextPos + Vector3.new(0, pet.sphereY, 0), pet.sphereRadius)
			if want >= 1 then
				pet.fade = 1
			else -- (quick to fade out of your way, gentler coming back)
				pet.fade += (want - pet.fade) * math.min(1, stepDt * (if want > pet.fade then 40 else 8))
			end
			pet.shownFade = PetFade.Set(pet.parts, pet.fade, pet.shownFade)
			-- its light and particles go with it: a faded pet sheds no embers or sparkles in your way
			updateEffects(pet, not reduced and not farDetail and pet.fade < 0.3, moving, now)
			-- animation
			if pet.animator and not farDetail and ownerDistance < ANIMATE_DISTANCE then
				if os.clock() >= pet.oneShotUntil then
					local clip = if moving then "Hop" else "Idle"
					if pet.clip ~= clip then
						pet.animator:Play(clip, true, 0.2)
						pet.clip = clip
					end
				end
				pcall(pet.animator.Step, pet.animator, stepDt)
			end
		end
	end
	if #moveParts > 0 then
		Workspace:BulkMoveTo(moveParts, moveFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end)

-- ---------------------------------------------------------------- Santa hats

-- While the Christmas event is on, every pet you see wears a Santa hat (SantaHat), unless you turned "Santa hats" off
-- in Settings; they come off the moment either changes. A hat's parts join the pet's, so it fades with it.
local SantaHat = require(script.Parent:WaitForChild("SantaHat"))
task.spawn(function()
	while true do
		local wanted = SantaHat.Wanted()
		for _, state in owners do
			for _, pet in state.pets do
				if wanted and not pet.hat and pet.model.Parent then
					local hat, parts = SantaHat.Wear(pet.model, pet.creatureId)
					if hat then
						pet.hat = hat
						pet.hatParts = parts
						for _, part in parts do
							table.insert(pet.parts, part)
						end
						pet.shownFade = nil -- (the new parts take the pet's fade on the next frame)
					end
				elseif not wanted and pet.hat then
					pet.hat:Destroy()
					local gone = {}
					for _, part in pet.hatParts do
						gone[part] = true
					end
					local kept = {}
					for _, part in pet.parts do
						if not gone[part] then
							table.insert(kept, part)
						end
					end
					pet.parts = kept
					pet.hat, pet.hatParts = nil, nil
				end
			end
		end
		task.wait(0.5)
	end
end)
