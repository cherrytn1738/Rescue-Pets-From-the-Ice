--[[
WorldLife.client: the wildlife (WorldDressingConfig.Wildlife). Client only, plain parts, nothing collides or can be
clicked; each kind only while the camera is near it (ShowDistance), every part moved in one Workspace:BulkMoveTo a frame.
 - Penguins: every so often one (or a pair) belly-slides down a path near you from the plaza's rim, slows, stands up and
   waddles off the path, then fades away.
 - Snow bunnies at their burrows in the gaps between the paths: little hops round home; come within FleeDistance and
   they hop away from you, and back once you've gone.
 - A seal on an ice floe, bobbing in a hole in a frozen pond; now and then it lifts its head.
 - Birds circling high over the plaza, flapping and gliding.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local MapConfig = require(ReplicatedStorage.MapConfig)
local WorldDressingConfig = require(ReplicatedStorage.WorldDressingConfig)
local WorldDressingRules = require(ReplicatedStorage.WorldDressingRules)
local WorldShapes = require(ReplicatedStorage.WorldShapes)
local Effects = require(script.Parent:WaitForChild("Effects"))

local SETTINGS = WorldDressingConfig.Wildlife
local localPlayer = Players.LocalPlayer
local random = Random.new()

local holder = Instance.new("Folder")
holder.Name = "Wildlife"
holder.Parent = Effects.Folder()

local terrainParams = RaycastParams.new()
terrainParams.FilterType = Enum.RaycastFilterType.Include
terrainParams.FilterDescendantsInstances = { Workspace.Terrain }
local function groundAt(x: number, z: number): number
	local hit = Workspace:Raycast(Vector3.new(x, 80, z), Vector3.new(0, -160, 0), terrainParams)
	return if hit then hit.Position.Y else MapConfig.Ground
end

-- ------------------------------------------------------------ rigs: anchored parts moved together
-- A rig is a list of { part, offset } placed by one frame (plus each part's own extra turn, for wings and heads).
local bulkParts, bulkFrames = {}, {}
local function newRig(name: string)
	local model = Instance.new("Model")
	model.Name = name
	return { model = model, pieces = {}, at = CFrame.identity }
end
local function piece(rig, name: string, size: Vector3, offset: CFrame, color: Color3, shape: string?, material: Enum.Material?)
	local part
	if shape == "Ball" then
		part = WorldShapes.Ball(rig.model, name, size.X, offset, color, material)
	elseif shape == "Ellipsoid" then
		part = WorldShapes.Ellipsoid(rig.model, name, size, offset, color, material)
	elseif shape == "Wedge" then
		part = WorldShapes.Wedge(rig.model, name, size, offset, color, material)
	elseif shape == "Cylinder" then
		part = WorldShapes.Cylinder(rig.model, name, size.X, size.Y, offset, color, material)
	else
		part = WorldShapes.Part(rig.model, name, size, offset, color, material)
	end
	part.CastShadow = false
	local entry = { part = part, offset = offset, extra = CFrame.identity }
	rig.pieces[name] = entry
	table.insert(rig.pieces, entry)
	return entry
end
local function place(rig, frame: CFrame)
	rig.at = frame
	for _, entry in ipairs(rig.pieces) do
		table.insert(bulkParts, entry.part)
		table.insert(bulkFrames, frame * entry.offset * entry.extra)
	end
end
local function setFade(rig, amount: number)
	for _, entry in ipairs(rig.pieces) do
		entry.part.LocalTransparencyModifier = amount
	end
end

local function cameraPosition(): Vector3
	local camera = Workspace.CurrentCamera
	return if camera then camera.CFrame.Position else Vector3.zero
end

local function characterPosition(): Vector3?
	local character = localPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root then (root :: BasePart).Position else nil
end

-- ------------------------------------------------------------ penguins
local BLACK, WHITE, ORANGE = Color3.fromRGB(34, 38, 48), Color3.fromRGB(245, 248, 252), Color3.fromRGB(255, 160, 40)

local function newPenguin()
	local rig = newRig("Penguin")
	piece(rig, "Body", Vector3.new(1.5, 2.1, 1.3), CFrame.new(0, 1.05, 0), BLACK, "Ellipsoid")
	piece(rig, "Belly", Vector3.new(1.15, 1.7, 0.8), CFrame.new(0, 0.95, -0.3), WHITE, "Ellipsoid")
	piece(rig, "Head", Vector3.new(1, 1, 1), CFrame.new(0, 2.25, -0.05), BLACK, "Ball")
	piece(rig, "Face", Vector3.new(0.75, 0.6, 0.5), CFrame.new(0, 2.2, -0.32), WHITE, "Ellipsoid")
	piece(rig, "Beak", Vector3.new(0.22, 0.18, 0.45), CFrame.new(0, 2.15, -0.62), ORANGE, "Wedge") -- (its point forward)
	for _, side in { -1, 1 } do
		piece(rig, "Eye" .. side, Vector3.new(0.14, 0.14, 0.14), CFrame.new(side * 0.2, 2.35, -0.5), BLACK, "Ball")
		piece(rig, "Flipper" .. side, Vector3.new(0.18, 1.1, 0.5), CFrame.new(side * 0.78, 1.25, 0) * CFrame.Angles(0, 0, math.rad(side * 12)), BLACK)
		piece(rig, "Foot" .. side, Vector3.new(0.4, 0.12, 0.6), CFrame.new(side * 0.3, 0.06, -0.25), ORANGE)
	end
	rig.model.Parent = holder
	return rig
end

local penguins = {} -- active: { rig, path, along, side, phase, t, speed, stop }
local nextPenguin = os.clock() + random:NextNumber(4, 10)

local function startPenguins(eye: Vector3)
	local settings = SETTINGS.Penguins
	-- the path whose middle is nearest the camera, if it's near enough
	local best, bestDistance = nil, math.huge
	for index = 1, MapConfig.PlotCount do
		local x, z = WorldDressingRules.PlazaPoint((index - 1) * 360 / MapConfig.PlotCount, settings.From + 25)
		local distance = (Vector3.new(x, MapConfig.Ground, z) - eye).Magnitude
		if distance < bestDistance then
			best, bestDistance = index, distance
		end
	end
	if not best or bestDistance > SETTINGS.ShowDistance * 0.6 then
		return
	end
	local count = if random:NextNumber() < 0.45 then 2 else 1
	local side = if random:NextNumber() < 0.5 then -1 else 1
	for k = 1, count do
		table.insert(penguins, {
			rig = newPenguin(),
			degrees = (best - 1) * 360 / MapConfig.PlotCount,
			along = settings.From - (k - 1) * 3,
			offset = side * (1.5 + (k - 1) * 1.6),
			side = side,
			phase = "Wait",
			startAt = os.clock() + (k - 1) * 1.1,
			speed = settings.Speed * random:NextNumber(0.9, 1.1),
			slide = random:NextNumber(settings.Slide[1], settings.Slide[2]),
			slid = 0,
			t = 0,
		})
	end
end

local function updatePenguins(dt: number, now: number)
	local settings = SETTINGS.Penguins
	for i = #penguins, 1, -1 do
		local p = penguins[i]
		local a = math.rad(p.degrees)
		local outward = Vector3.new(math.sin(a), 0, math.cos(a))
		local across = Vector3.new(outward.Z, 0, -outward.X)
		local base = outward * (p.along) + across * p.offset
		local ground = MapConfig.Ground + 0.4 -- (the path's top)
		local frame
		if p.phase == "Wait" then
			if now >= p.startAt then
				p.phase = "Slide"
			end
			frame = CFrame.lookAt(Vector3.new(base.X, ground - 4, base.Z), Vector3.new(base.X, ground - 4, base.Z) + outward)
		elseif p.phase == "Slide" then
			local left = p.slide - p.slid
			local speed = p.speed * math.clamp(left / 8, 0.15, 1)
			p.slid += speed * dt
			p.along += speed * dt
			local position = Vector3.new(base.X, ground + 0.7, base.Z)
			-- on its belly, head first, wobbling a little
			frame = CFrame.lookAt(position, position + outward) * CFrame.Angles(math.rad(-80), 0, math.rad(math.sin(now * 9) * 4)) * CFrame.new(0, -1, 0)
			if p.slid >= p.slide then
				p.phase, p.t = "StandUp", 0
			end
		elseif p.phase == "StandUp" then
			p.t += dt / 0.45
			local position = Vector3.new(base.X, ground, base.Z)
			local tilt = (1 - math.min(p.t, 1)) * -80
			frame = CFrame.lookAt(position, position + outward) * CFrame.new(0, 0.7 * (1 - math.min(p.t, 1)), 0) * CFrame.Angles(math.rad(tilt), 0, 0)
			if p.t >= 1 then
				p.phase, p.t = "Waddle", 0
			end
		elseif p.phase == "Waddle" then
			p.t += dt
			p.offset += p.side * settings.Waddle * dt
			local position = Vector3.new(base.X, ground, base.Z)
			local facing = across * p.side
			frame = CFrame.lookAt(position, position + facing) * CFrame.Angles(0, 0, math.rad(math.sin(p.t * 10) * 9))
			if p.t > 4 then
				local fade = math.clamp((p.t - 4) / 1, 0, 1)
				setFade(p.rig, fade)
				if fade >= 1 then
					p.rig.model:Destroy()
					table.remove(penguins, i)
					continue
				end
			end
		end
		place(p.rig, frame)
	end
end

-- ------------------------------------------------------------ snow bunnies
local function newBunny()
	local rig = newRig("Bunny")
	local fur, inner = Color3.fromRGB(250, 250, 252), Color3.fromRGB(255, 196, 210)
	piece(rig, "Body", Vector3.new(1, 0.9, 1.35), CFrame.new(0, 0.5, 0.1), fur, "Ellipsoid")
	piece(rig, "Head", Vector3.new(0.75, 0.75, 0.75), CFrame.new(0, 0.95, -0.55), fur, "Ball")
	piece(rig, "Tail", Vector3.new(0.35, 0.35, 0.35), CFrame.new(0, 0.6, 0.8), fur, "Ball")
	for _, side in { -1, 1 } do
		piece(rig, "Ear" .. side, Vector3.new(0.16, 0.75, 0.28), CFrame.new(side * 0.16, 1.55, -0.5) * CFrame.Angles(math.rad(-12), 0, math.rad(side * 10)), fur)
		piece(rig, "Inner" .. side, Vector3.new(0.05, 0.5, 0.16), CFrame.new(side * 0.16, 1.55, -0.6) * CFrame.Angles(math.rad(-12), 0, math.rad(side * 10)), inner)
		piece(rig, "Eye" .. side, Vector3.new(0.12, 0.12, 0.12), CFrame.new(side * 0.22, 1.02, -0.86), Color3.fromRGB(30, 30, 40), "Ball")
	end
	rig.model.Parent = holder
	return rig
end

local burrows = {}
for _, spot in SETTINGS.Bunnies.Burrows do
	local x, z = WorldDressingRules.PlazaPoint(spot.Degrees, spot.Radius)
	table.insert(burrows, { home = Vector3.new(x, 0, z), bunnies = nil })
end

local function hopTo(b, target: Vector3, now: number)
	b.from = b.position
	b.to = Vector3.new(target.X, groundAt(target.X, target.Z), target.Z)
	b.hopStart = now
	local flat = Vector3.new(b.to.X - b.from.X, 0, b.to.Z - b.from.Z)
	if flat.Magnitude > 0.05 then
		b.facing = flat.Unit
	end
end

local function updateBunnies(eye: Vector3, now: number)
	local settings = SETTINGS.Bunnies
	local me = characterPosition()
	for _, burrow in burrows do
		local near = (burrow.home - eye).Magnitude < SETTINGS.ShowDistance
		if not near then
			if burrow.bunnies then
				for _, b in burrow.bunnies do
					b.rig.model:Destroy()
				end
				burrow.bunnies = nil
			end
			continue
		end
		if not burrow.bunnies then
			burrow.bunnies = {}
			for k = 1, settings.PerBurrow do
				local angle = random:NextNumber(0, math.pi * 2)
				local start = burrow.home + Vector3.new(math.cos(angle), 0, math.sin(angle)) * random:NextNumber(0.5, settings.Home)
				local position = Vector3.new(start.X, groundAt(start.X, start.Z), start.Z)
				table.insert(burrow.bunnies, { rig = newBunny(), position = position, facing = Vector3.new(math.cos(angle * k), 0, math.sin(angle * k)), nextHop = now + random:NextNumber(0.5, 4) })
			end
		end
		for _, b in burrow.bunnies do
			local height = 0
			if b.hopStart then
				local t = (now - b.hopStart) / settings.HopSeconds
				if t >= 1 then
					b.position = b.to
					b.hopStart = nil
				else
					b.position = b.from:Lerp(b.to, t)
					height = math.sin(t * math.pi) * 0.7
				end
			end
			if not b.hopStart and now >= b.nextHop then
				local away = me and Vector3.new(b.position.X - me.X, 0, b.position.Z - me.Z)
				if away and away.Magnitude < settings.FleeDistance * 1.5 then
					-- run from you, a bit to the side
					local direction = (if away.Magnitude > 0.1 then away.Unit else Vector3.new(1, 0, 0))
					direction = (CFrame.Angles(0, random:NextNumber(-0.5, 0.5), 0) * direction)
					hopTo(b, b.position + direction * settings.HopLength, now)
					b.nextHop = now + settings.HopSeconds + 0.05
				else
					local fromHome = Vector3.new(burrow.home.X - b.position.X, 0, burrow.home.Z - b.position.Z)
					local target
					if fromHome.Magnitude > settings.Home then
						target = b.position + fromHome.Unit * math.min(settings.HopLength * 0.6, fromHome.Magnitude) -- (home again)
					else
						local angle = random:NextNumber(0, math.pi * 2)
						target = b.position + Vector3.new(math.cos(angle), 0, math.sin(angle)) * random:NextNumber(0.8, 2)
					end
					hopTo(b, target, now)
					b.nextHop = now + settings.HopSeconds + random:NextNumber(1.5, 5)
				end
			end
			local twitch = if b.hopStart then 0 else math.sin(now * 3 + b.position.X) * 0.03
			local position = b.position + Vector3.new(0, height + twitch, 0)
			place(b.rig, CFrame.lookAt(position, position + b.facing))
		end
	end
end

-- ------------------------------------------------------------ the seal on its floe
local seal = nil
local function buildSeal(): any
	local settings = SETTINGS.Seal
	local x, z = WorldDressingRules.PlazaPoint(settings.Degrees, settings.Radius)
	local ground = groundAt(x, z)
	local rig = newRig("Seal")
	local grey, dark = Color3.fromRGB(150, 160, 176), Color3.fromRGB(60, 66, 80)
	piece(rig, "Floe", Vector3.new(0.9, settings.Floe * 2, settings.Floe * 2), CFrame.new(0, 0.2, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(226, 240, 252), "Cylinder", Enum.Material.Glacier)
	piece(rig, "Body", Vector3.new(1.8, 1.4, 4.2), CFrame.new(0, 1.25, 0.3), grey, "Ellipsoid")
	piece(rig, "Tail", Vector3.new(1.4, 0.3, 1), CFrame.new(0, 0.75, 2.6), grey)
	for _, side in { -1, 1 } do
		piece(rig, "Flipper" .. side, Vector3.new(0.9, 0.18, 0.6), CFrame.new(side * 1, 0.85, -0.4) * CFrame.Angles(0, math.rad(side * -25), 0), grey)
	end
	local head = piece(rig, "Head", Vector3.new(1.2, 1.2, 1.2), CFrame.new(0, 1.7, -1.9), grey, "Ball")
	local nose = piece(rig, "Nose", Vector3.new(0.3, 0.25, 0.2), CFrame.new(0, 1.62, -2.5), dark, "Ball")
	local eyes = {}
	for _, side in { -1, 1 } do
		table.insert(eyes, piece(rig, "Eye" .. side, Vector3.new(0.2, 0.2, 0.2), CFrame.new(side * 0.3, 1.88, -2.35), dark, "Ball"))
	end
	-- the hole in the pond's ice: dark water round the floe
	local water = WorldShapes.Cylinder(rig.model, "Water", 0.1, settings.Floe * 3.2, CFrame.new(x, ground + 0.06, z) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(34, 74, 110), Enum.Material.Glass)
	water.Transparency = 0.1
	water.Reflectance = 0.25
	water.CastShadow = false
	rig.model.Parent = holder
	return { rig = rig, centre = Vector3.new(x, ground + 0.05, z), headParts = { head, nose, eyes[1], eyes[2] }, lift = 0, nextLift = os.clock() + 3 }
end

local function updateSeal(eye: Vector3, now: number)
	local settings = SETTINGS.Seal
	local x, z = WorldDressingRules.PlazaPoint(settings.Degrees, settings.Radius)
	if (Vector3.new(x, eye.Y, z) - eye).Magnitude > SETTINGS.ShowDistance then
		if seal then
			seal.rig.model:Destroy()
			seal = nil
		end
		return
	end
	if not seal then
		seal = buildSeal()
	end
	-- the head lifts now and then
	if now >= seal.nextLift then
		seal.liftStart = now
		seal.nextLift = now + random:NextNumber(5, 10)
	end
	local lift = 0
	if seal.liftStart then
		local t = (now - seal.liftStart) / 2.4
		lift = if t < 1 then math.sin(t * math.pi) else 0
	end
	for _, entry in seal.headParts do
		entry.extra = CFrame.new(0, lift * 0.5, lift * 0.25)
	end
	local bob = math.sin(now * 1.3) * 0.12
	local frame = CFrame.new(seal.centre + Vector3.new(0, bob, 0)) * CFrame.Angles(math.rad(math.sin(now * 0.9) * 2), math.rad(now * 2 % 360), math.rad(math.sin(now * 1.1) * 2))
	place(seal.rig, frame)
end

-- ------------------------------------------------------------ birds over the plaza
local birds = nil
local function buildBirds()
	local settings = SETTINGS.Birds
	local list = {}
	for k = 1, settings.Count do
		local rig = newRig("Bird")
		local grey = Color3.fromRGB(70, 78, 96)
		piece(rig, "Body", Vector3.new(0.6, 0.5, 1.5), CFrame.identity, grey, "Ellipsoid")
		piece(rig, "Head", Vector3.new(0.45, 0.45, 0.45), CFrame.new(0, 0.1, -0.75), grey, "Ball")
		for _, side in { -1, 1 } do
			piece(rig, "Wing" .. side, Vector3.new(1.8, 0.08, 0.7), CFrame.new(side * 1, 0.05, 0), Color3.fromRGB(58, 64, 82))
		end
		rig.model.Parent = holder
		table.insert(list, {
			rig = rig,
			height = random:NextNumber(settings.Height[1], settings.Height[2]),
			radius = random:NextNumber(settings.Radius[1], settings.Radius[2]),
			period = random:NextNumber(settings.Seconds[1], settings.Seconds[2]),
			phase = k / settings.Count * math.pi * 2,
			flap = random:NextNumber(0, 10),
		})
	end
	return list
end

local function updateBirds(eye: Vector3, now: number)
	if Vector3.new(eye.X, 0, eye.Z).Magnitude > 260 then
		if birds then
			for _, bird in birds do
				bird.rig.model:Destroy()
			end
			birds = nil
		end
		return
	end
	birds = birds or buildBirds()
	for _, bird in birds do
		local angle = bird.phase + now / bird.period * math.pi * 2
		local position = Vector3.new(math.sin(angle) * bird.radius, bird.height + math.sin(now * 0.7 + bird.phase) * 2, math.cos(angle) * bird.radius)
		local ahead = Vector3.new(math.cos(angle), 0, -math.sin(angle)) -- (the circle's tangent)
		-- flapping in bursts, gliding between
		local burst = (now + bird.flap) % 6 < 2.2
		local wing = if burst then math.sin(now * 14) * 35 else 6
		for _, side in { -1, 1 } do
			local entry = bird.rig.pieces["Wing" .. side]
			entry.extra = CFrame.new(-side * 1, 0, 0) * CFrame.Angles(0, 0, math.rad(side * wing)) * CFrame.new(side * 1, 0, 0)
		end
		place(bird.rig, CFrame.lookAt(position, position + ahead) * CFrame.Angles(0, 0, math.rad(-14)))
	end
end

-- ------------------------------------------------------------ every frame
RunService.Heartbeat:Connect(function(dt)
	local now = os.clock()
	local eye = cameraPosition()
	table.clear(bulkParts)
	table.clear(bulkFrames)
	if now >= nextPenguin then
		nextPenguin = now + random:NextNumber(SETTINGS.Penguins.Every[1], SETTINGS.Penguins.Every[2])
		if #penguins == 0 then
			startPenguins(eye)
		end
	end
	updatePenguins(dt, now)
	updateBunnies(eye, now)
	updateSeal(eye, now)
	updateBirds(eye, now)
	if #bulkParts > 0 then
		Workspace:BulkMoveTo(bulkParts, bulkFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end)
