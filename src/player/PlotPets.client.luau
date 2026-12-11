--[[
PlotPets.client: the pets wandering in the plots (WorldDressingConfig.PlotPets; the server publishes each plot's list
as its attribute WanderPets: WorldDressing/PlotPets). Client only, nothing collides or can be clicked.

 - Which: the plots near the camera, your own first, then by distance, none further than ShowDistance; at most MaxShown
   pets at once (ShowDistancePhone and MaxShownPhone on a touch screen or with reduced effects). Built a couple at a
   time, so a plot coming into range never hitches.
 - What they do: each walks (Hop) to a spot in its zone (plot-space rectangles clear of the tapping spot, the footpath,
   the ice and the pads), rests there (Idle) for a while, sometimes plays first (Cheer), then walks on. Flyers hover.
   Further than AnimateDistance they stand still.
 - Looks as PetFollow's: the variant, Golden, the Santa hat while the event's on (and the setting), faded out of the
   way of your view of you and your ice (PetFade).
]]
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CreatureConfig = require(ReplicatedStorage.CreatureConfig)
local MapConfig = require(ReplicatedStorage.MapConfig)
local PetLooks = require(ReplicatedStorage.Pets.PetLooks)
local UIKit = require(ReplicatedStorage.UIKit)
local WorldDressingConfig = require(ReplicatedStorage.WorldDressingConfig)
local Effects = require(script.Parent:WaitForChild("Effects"))
local PetFade = require(script.Parent:WaitForChild("PetFade"))
local PetVariants = require(script.Parent:WaitForChild("PetVariants"))
local SantaHat = require(script.Parent:WaitForChild("SantaHat"))

local SETTINGS = WorldDressingConfig.PlotPets
local localPlayer = Players.LocalPlayer
local random = Random.new()

local plots = {} -- [index] = { key, entries, pets = { [slot] = pet } }
local builds = {} -- slots waiting to be built: { index, slot }

local function folder(): Folder
	local parent = Effects.Folder()
	local found = parent:FindFirstChild("PlotPets")
	if not found then
		found = Instance.new("Folder")
		found.Name = "PlotPets"
		found.Parent = parent
	end
	return found
end

local terrainParams = RaycastParams.new()
terrainParams.FilterType = Enum.RaycastFilterType.Include
terrainParams.FilterDescendantsInstances = { Workspace.Terrain }

-- The snow's height at a plot-space point (the terrain's drifts and ice under the plot's invisible floor).
local function groundAt(index: number, x: number, z: number): Vector3
	local point = MapConfig.PlotPoint(index, x, z, 0)
	local hit = Workspace:Raycast(point + Vector3.new(0, 25, 0), Vector3.new(0, -50, 0), terrainParams)
	return Vector3.new(point.X, if hit then math.max(hit.Position.Y, MapConfig.Ground - 1) else MapConfig.Ground, point.Z)
end

local function zoneOf(slot: number)
	return SETTINGS.Zones[(slot - 1) % #SETTINGS.Zones + 1]
end

local function randomSpot(zone, from: Vector2?): Vector2
	local spot = Vector2.zero
	for _ = 1, 8 do
		spot = Vector2.new(random:NextNumber(zone.MinX, zone.MaxX), random:NextNumber(zone.MinZ, zone.MaxZ))
		if not from or (spot - from).Magnitude >= SETTINGS.WalkAtLeast then
			break
		end
	end
	return spot
end

local function destroy(pet)
	if pet and pet.model then
		pet.model:Destroy()
	end
end

local function build(index: number, slot: number, entry)
	local zone = zoneOf(slot)
	local spot = randomSpot(zone)
	local ground = groundAt(index, spot.X, spot.Y)
	local facing = MapConfig.PlotCFrame(index).Rotation * CFrame.Angles(0, random:NextNumber(0, math.pi * 2), 0)
	local start = CFrame.new(ground) * facing
	local model = PetLooks.Build(entry.CreatureId, start, PetVariants.BuildLook(entry.Variant, entry.Golden),
		{ Strip = true, KeepTwin = PetVariants.KeepsTwin(entry.Variant) and not entry.Golden })
	if not model then
		return nil
	end
	local size = CreatureConfig.PetSize(entry.CreatureId)
	local variant = PetVariants.Apply(model, entry.CreatureId, entry.Variant, size)
	model.Name = "Wander_" .. index .. "_" .. slot
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
		end
	end
	local centre, radius = PetFade.Sphere(model)
	local flying = model:GetAttribute("Flying") == true
	local pet = {
		model = model,
		creatureId = entry.CreatureId,
		variant = variant,
		flying = flying,
		hover = if flying then SETTINGS.FlyHeight + size * 0.2 else 0,
		size = size,
		parts = {},
		sphereY = centre.Y - start.Position.Y,
		sphereRadius = radius,
		animator = PetLooks.Animator(model, entry.CreatureId),
		clip = "Idle",
		at = start,
		spot = spot,
		target = nil,
		speed = random:NextNumber(SETTINGS.WalkSpeed[1], SETTINGS.WalkSpeed[2]),
		restUntil = os.clock() + random:NextNumber(0.5, SETTINGS.RestSeconds[2]),
		playUntil = 0,
		fade = 0,
		shownFade = 0,
		hat = false,
		zone = zone,
	}
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and (part.Transparency < 1 or part:GetAttribute("Set") == "Far") then
			table.insert(pet.parts, part)
		end
	end
	if pet.animator then
		pet.animator:Play("Idle", true, 0)
		pet.animator.Time = random:NextNumber(0, 2)
	end
	model:PivotTo(start + Vector3.new(0, pet.hover, 0))
	model.Parent = folder()
	return pet
end

-- Which plots' pets show here, and how many of each.
local function phone(): boolean
	return UIKit.TouchLayout() or Effects.Reduced()
end

local function choose()
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local eye = camera.CFrame.Position
	local small = phone()
	local maxDistance = if small then SETTINGS.ShowDistancePhone else SETTINGS.ShowDistance
	local maxShown = if small then SETTINGS.MaxShownPhone else SETTINGS.MaxShown
	local mine = localPlayer:GetAttribute("PlotIndex")
	local order = {}
	for index, state in plots do
		if #state.entries > 0 then
			local distance = (MapConfig.PlotCFrame(index).Position - eye).Magnitude
			if index == mine or distance <= maxDistance then
				table.insert(order, { index = index, distance = if index == mine then -1 else distance })
			end
		end
	end
	table.sort(order, function(a, b)
		return a.distance < b.distance
	end)
	local shown = {}
	local left = maxShown
	for _, item in order do
		local count = math.min(#plots[item.index].entries, left)
		shown[item.index] = count
		left -= count
	end
	table.clear(builds)
	for index, state in plots do
		local count = shown[index] or 0
		for slot, pet in state.pets do
			if slot > count then
				destroy(pet)
				state.pets[slot] = nil
			end
		end
		for slot = 1, count do
			if not state.pets[slot] then
				table.insert(builds, { index = index, slot = slot })
			end
		end
	end
end

local function refresh(index: number, plot: Model)
	local text = plot:GetAttribute("WanderPets") or "[]"
	local state = plots[index]
	if state and state.key == text then
		return
	end
	if state then
		for _, pet in state.pets do
			destroy(pet)
		end
	end
	local ok, list = pcall(HttpService.JSONDecode, HttpService, text)
	local entries = {}
	if ok and type(list) == "table" then
		for _, entry in list do
			if type(entry) == "table" and type(entry.CreatureId) == "string" and CreatureConfig.Get(entry.CreatureId) then
				table.insert(entries, entry)
			end
		end
	end
	plots[index] = { key = text, entries = entries, pets = {} }
end

local function watch(plot: Instance)
	local index = plot:GetAttribute("Index")
	if not (plot:IsA("Model") and type(index) == "number") then
		return
	end
	plot:GetAttributeChangedSignal("WanderPets"):Connect(function()
		refresh(index, plot)
		choose()
	end)
	refresh(index, plot)
end

local plotsFolder = Workspace:WaitForChild("Plots")
plotsFolder.ChildAdded:Connect(watch)
for _, plot in plotsFolder:GetChildren() do
	watch(plot)
end

-- one walk step or rest for a pet; returns the frame it stands at
local function step(index: number, pet, dt: number, now: number): CFrame
	if pet.target then
		local position = pet.at.Position
		local goal = pet.target
		local flat = Vector3.new(goal.X - position.X, 0, goal.Z - position.Z)
		local distance = flat.Magnitude
		if distance < 0.3 then
			pet.target = nil
			pet.restUntil = now + random:NextNumber(SETTINGS.RestSeconds[1], SETTINGS.RestSeconds[2])
			if pet.animator and random:NextNumber() < SETTINGS.PlayChance then
				pet.animator:Play("Cheer", false, 0.1)
				pet.clip = "Cheer"
				pet.playUntil = now + 1.3
			end
			return CFrame.new(Vector3.new(goal.X, goal.Y, goal.Z)) * pet.at.Rotation
		end
		local move = flat.Unit * math.min(distance, pet.speed * dt)
		local nextPosition = Vector3.new(position.X + move.X, position.Y + (goal.Y - position.Y) * math.min(1, dt * 4), position.Z + move.Z)
		local turned = CFrame.lookAt(nextPosition, nextPosition + flat).Rotation
		return CFrame.new(nextPosition) * pet.at.Rotation:Lerp(turned, math.min(1, dt * 6))
	end
	if now >= pet.restUntil and now >= pet.playUntil then
		local spot = randomSpot(pet.zone, pet.spot)
		pet.spot = spot
		pet.target = groundAt(index, spot.X, spot.Y)
	end
	return pet.at
end

local lastChoose = 0
local lastHats = 0
RunService.RenderStepped:Connect(function(dt)
	local now = os.clock()
	if now - lastChoose > 0.5 then
		lastChoose = now
		choose()
	end
	-- a couple of builds a frame at most
	for _ = 1, 2 do
		local job = table.remove(builds, 1)
		if not job then
			break
		end
		local state = plots[job.index]
		local entry = state and state.entries[job.slot]
		if entry and not state.pets[job.slot] then
			state.pets[job.slot] = build(job.index, job.slot, entry) or false
		end
	end
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local eye = camera.CFrame.Position
	local hats = now - lastHats > 2
	local wantHats = hats and SantaHat.Wanted()
	if hats then
		lastHats = now
	end
	local moveParts, moveFrames = {}, {}
	for index, state in plots do
		for _, pet in state.pets do
			if not pet then
				continue
			end
			if hats and wantHats ~= pet.hat then
				pet.hat = wantHats
				if wantHats then
					local _, hatParts = SantaHat.Wear(pet.model, pet.creatureId)
					for _, part in hatParts or {} do
						table.insert(pet.parts, part)
					end
				else
					SantaHat.Remove(pet.model)
				end
			end
			local distance = (pet.at.Position - eye).Magnitude
			if distance > SETTINGS.AnimateDistance then
				continue -- (far: it stands still)
			end
			local frame = step(index, pet, dt, now)
			local moving = pet.target ~= nil
			if frame ~= pet.at then
				pet.at = frame
				local root = pet.model.PrimaryPart
				local shown = frame + Vector3.new(0, pet.hover, 0)
				if root then
					table.insert(moveParts, root)
					table.insert(moveFrames, shown * root.PivotOffset:Inverse())
				else
					pet.model:PivotTo(shown)
				end
			end
			-- out of your way
			local want = PetFade.Want(pet.parts, pet.at.Position + Vector3.new(0, pet.hover + pet.sphereY, 0), pet.sphereRadius)
			pet.fade += (want - pet.fade) * math.min(1, dt * (if want > pet.fade then 30 else 6))
			pet.shownFade = PetFade.Set(pet.parts, pet.fade, pet.shownFade)
			if pet.variant and now - (pet.variantAt or 0) > 0.05 then
				pet.variantAt = now
				pet.variant.Step(now)
			end
			if pet.animator then
				if now >= pet.playUntil then
					local clip = if moving then "Hop" else "Idle"
					if pet.clip ~= clip then
						pet.animator:Play(clip, true, 0.2)
						pet.clip = clip
					end
				end
				pcall(pet.animator.Step, pet.animator, dt)
			end
		end
	end
	if #moveParts > 0 then
		Workspace:BulkMoveTo(moveParts, moveFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end)
