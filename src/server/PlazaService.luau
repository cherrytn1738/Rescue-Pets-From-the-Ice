--[[
PlazaService: the plaza in the middle of the plot ring (docs/GAME_DESIGN.md, "Plot and map layout").
Server only. Greybox, built at start in Workspace.Plaza:
 - a round snow plaza around the spawn point, and a snow path from the plaza to each plot's open front;
 - three leaderboard boards (LeaderboardService fills them), the codes board (opens the Codes window),
   the daily chest and the group chest (RewardService), and a snow garden of pines, drifts and ice crystals; the Ice
   Comet lands at CometSpot (IceCometService);
 - the showcase dark tower (MapConfig.Showcase): Workspace.Showcase, a full-size Eclipse Tower on a plinth beyond the
   plaza's edge with a "Build your own!" sign, owned by nobody. It is published like a plot's station (the attributes
   Look_<Id> and Pivot_<Id>, a Buildings folder), so BuildingEffects gives it its effects, far version and sky beam;
 - the PLOT button's request (GoHome): sends the player to their plot's tapping spot (TeleportRules decides,
   PlotService moves them), at most every GameConfig.Teleport.CooldownSeconds, and tells nearby clients to poof the
   snow where they left and arrived (GameEvent "Teleported"). GoHome "Comet" (GO! on the Ice Comet's announcement)
   does the same to the spot beside the comet's crater that IceCometService picks (SetCometArrival), while one stands.
Players spawn in the plaza (the place's SpawnLocation); a glowing guide line leads them home
(PlotGuide.client).
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local BuildingConfig = require(ReplicatedStorage.BuildingConfig)
local GameConfig = require(ReplicatedStorage.GameConfig)
local MapConfig = require(ReplicatedStorage.MapConfig)
local UITheme = require(ReplicatedStorage.UITheme)
local PlayerEffects = require(script.Parent.PlayerEffects)
local PlotService = require(script.Parent.PlotService)
local TeleportRules = require(script.Parent.TeleportRules)

local PlazaService = {}

PlazaService.CometSpot = Vector3.new(0, MapConfig.Ground, -34) -- where the Ice Comet lands (the crater's centre)
local cometArrival = nil -- function() -> CFrame? (IceCometService: where GO! puts you, nil when no comet stands)

function PlazaService.SetCometArrival(callback)
	cometArrival = callback
end

local SNOW = Color3.fromRGB(236, 244, 252)
local PATH = Color3.fromRGB(205, 225, 245)
local folder
local lastHome = {}
-- [player] = { from = CFrame?, character }: a GO! to the comet still to come back from (ReturnFromComet). from: where
-- they stood, if it was within tap range of their own block (GameConfig.Taps.MaxDistance from its face); else nil:
-- their plot's tap spot (PlotService.SendHome)
local cometTrips = {}

local function teleported(player: Player, from: Vector3, root: BasePart)
	local gameEvent = ReplicatedStorage:FindFirstChild("GameEvent")
	if gameEvent and root.Parent then
		gameEvent:FireAllClients("Teleported", { UserId = player.UserId, From = from, To = root.Position })
	end
end

-- Brings a player who took GO! to the comet back to their block, within tap range: the spot they left, if they were in
-- range there, else their plot's tap spot (PlotService.SendHome). IceCometService calls it once they have Comet Power
-- (GameConfig.IceComet.ReturnSeconds later), and when the comet goes for anyone still beside it. False when there is
-- no trip to come back from, or no live character.
function PlazaService.ReturnFromComet(player: Player): boolean
	local trip = cometTrips[player]
	cometTrips[player] = nil
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not trip or not root or not humanoid or humanoid.Health <= 0 or trip.character ~= character
		or PlayerEffects.Busy(player) == "jailed" then
		return false
	end
	local from = (root :: BasePart).Position
	local moved
	if trip.from then
		pcall(function()
			player:RequestStreamAroundAsync(trip.from.Position, GameConfig.Teleport.StreamSeconds)
		end)
		moved = player.Character == character and character.Parent ~= nil
		if moved then
			(character :: Model):PivotTo(trip.from)
		end
	else
		moved = PlotService.SendHome(player)
	end
	if moved then
		lastHome[player] = os.clock() -- (the PLOT button's cooldown counts from here too)
		teleported(player, from, root :: BasePart)
		print(`[Comet] {player.Name} back at their block ({if trip.from then "the spot they left" else "their plot's tap spot"})`)
	end
	return moved
end

-- The comet has gone: everyone still on a GO! trip and still beside it goes back to their block; the others (they
-- walked away on their own) just forget the trip.
function PlazaService.EndCometTrips()
	for player in table.clone(cometTrips) do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local near = root ~= nil and (root.Position - PlazaService.CometSpot).Magnitude <= GameConfig.IceComet.ReturnNear
		if near then
			task.spawn(PlazaService.ReturnFromComet, player)
		else
			cometTrips[player] = nil
		end
	end
end

local function part(parent, name, size, cframe, color, material, shape)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Material = material or Enum.Material.Snow
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	if shape then
		p.Shape = shape
	end
	p.Parent = parent
	return p
end

local function sign(target: BasePart, text: string, face: Enum.NormalId?)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Sign"
	gui.Face = face or Enum.NormalId.Front
	gui.CanvasSize = Vector2.new(400, 400 * target.Size.Y / math.max(target.Size.X, 0.1))
	gui.LightInfluence = 0
	gui.Parent = target
	local label = Instance.new("TextLabel")
	label.Name = "Text"
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0
	label.Text = text
	label.Parent = gui
	return label
end

-- A spot on the plaza: radius from the centre, angle in degrees (0 = +Z), facing the centre.
local function spot(radius: number, degrees: number, height: number): CFrame
	local a = math.rad(degrees)
	local position = Vector3.new(math.sin(a) * radius, MapConfig.Ground + height, math.cos(a) * radius)
	return CFrame.lookAt(position, Vector3.new(0, position.Y, 0))
end

-- The plaza's own model (ServerStorage.PlazaTemplates.<name>, built by tools/studio/build_templates.luau),
-- standing on the ground at groundCFrame over a plain Part that turns invisible and keeps its prompt, collision
-- and SurfaceGui sign. Returns the model, or nil when the template is missing (the plain Part stays).
local function dressPart(target: BasePart, name: string, groundCFrame: CFrame): Model?
	local templates = ServerStorage:FindFirstChild("PlazaTemplates")
	local template = templates and templates:FindFirstChild(name)
	if not template then
		warn(`[Plaza] ServerStorage.PlazaTemplates.{name} is missing: a plain part stands in`)
		return nil
	end
	local look = template:Clone()
	look.Name = name
	look:PivotTo(groundCFrame)
	look.Parent = target.Parent
	target.Transparency = 1
	return look
end

-- A floating label over a prop (the daily chest's model has a blank sign of its own)
local function floatingLabel(target: BasePart, text: string, height: number)
	local gui = Instance.new("BillboardGui")
	gui.Name = "Label"
	gui.Size = UDim2.fromScale(6, 1.4)
	gui.StudsOffsetWorldSpace = Vector3.new(0, height, 0)
	gui.LightInfluence = 0
	gui.MaxDistance = 120
	gui.Parent = target
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(150, 230, 255)
	label.TextStrokeTransparency = 0
	label.Text = text
	label.Parent = gui
end

-- A small snow garden standing on `at` (facing the plaza's centre): a few snowy pines cloned from the world's
-- scenery (Workspace.Scenery.Pines, tools/studio/build_world.luau; none if the place has none), snow drifts and ice
-- crystal clusters. Scenery only: the drifts and crystals don't collide, so nobody gets stuck.
local function snowGarden(at: CFrame)
	local garden = Instance.new("Model")
	garden.Name = "SnowGarden"
	garden.Parent = folder
	local scenery = Workspace:FindFirstChild("Scenery")
	local pines = scenery and scenery:FindFirstChild("Pines")
	local tall = pines and pines:FindFirstChild("PineTall")
	local short = pines and pines:FindFirstChild("PineShort")
	-- (the scenery pines are built for the hills, 20-50 studs tall: each copy is scaled to its height here)
	for _, tree in {
		{ tall, Vector3.new(-4, 0, 9), 21, 20 },
		{ short, Vector3.new(5, 0, 10), 14, 140 },
		{ short, Vector3.new(10, 0, 4), 11, 260 },
	} do
		local template = tree[1]
		if template and template:IsA("Model") then
			local copy = template:Clone()
			local _, size = copy:GetBoundingBox()
			copy:ScaleTo(copy:GetScale() * tree[3] / math.max(size.Y, 1))
			copy:PivotTo(at * CFrame.new(tree[2] - Vector3.new(0, 0.4, 0)) * CFrame.Angles(0, math.rad(tree[4]), 0))
			copy.Parent = garden
		end
	end
	-- drifts: squashed snow domes (a Ball part stays round, so a sphere mesh stretched to each size)
	for index, drift in {
		{ Vector3.new(12, 3.2, 8), Vector3.new(-3, 0, 6) },
		{ Vector3.new(9, 2.6, 7), Vector3.new(5, 0, 5) },
		{ Vector3.new(7, 2.2, 5), Vector3.new(-9, 0, 2) },
		{ Vector3.new(10, 2.8, 6), Vector3.new(1, 0, 12) },
	} do
		local mound = part(garden, "Drift" .. index, drift[1], at * CFrame.new(drift[2]), SNOW, Enum.Material.Snow)
		mound.CanCollide = false
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = mound
	end
	local ice = Color3.fromRGB(165, 220, 255)
	for cluster, centre in { Vector3.new(-3, 0, 2.5), Vector3.new(6, 0, 6.5), Vector3.new(-8, 0, 7) } do
		for k, shard in {
			{ Vector3.new(1.3, 4.6, 1.3), Vector3.new(0, 2, 0), 0, 8 },
			{ Vector3.new(1, 3.2, 1), Vector3.new(1, 1.3, 0.3), 35, -22 },
			{ Vector3.new(0.9, 2.6, 0.9), Vector3.new(-0.9, 1.1, 0.4), -40, 25 },
		} do
			local crystal = part(garden, "Crystal" .. cluster .. k, shard[1],
				at * CFrame.new(centre + shard[2]) * CFrame.Angles(0, math.rad(shard[3] + cluster * 40), math.rad(shard[4])), ice, Enum.Material.Glass)
			crystal.Transparency = 0.1
			crystal.CanCollide = false
		end
	end
end

-- A leaderboard: the carved ice-and-wood board (ServerStorage.PlazaTemplates.LeaderboardBoard, built by
-- tools/studio/build_templates.luau) with the invisible Face part carrying the SurfaceGui just in front of
-- its panel (and giving it collision). Without the template, the old navy slab and post stand in.
local function board(name: string, title: string, degrees: number)
	local model = Instance.new("Model")
	model.Name = name
	local face = part(model, "Face", Vector3.new(16, 20, 1), spot(58, degrees, 11), Color3.fromRGB(30, 60, 100), Enum.Material.SmoothPlastic)
	local templates = ServerStorage:FindFirstChild("PlazaTemplates")
	local template = templates and templates:FindFirstChild("LeaderboardBoard")
	if template then
		local look = template:Clone()
		look.Name = "Look"
		look:PivotTo(spot(58, degrees, 0))
		look.Parent = model
		face.Transparency = 1
	else
		warn("[Plaza] ServerStorage.PlazaTemplates.LeaderboardBoard is missing: a plain board stands in")
		part(model, "Post", Vector3.new(2, 2, 2), spot(58, degrees, 1), Color3.fromRGB(90, 110, 140), Enum.Material.Slate)
	end
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Board"
	gui.CanvasSize = Vector2.new(480, 600)
	gui.LightInfluence = 0
	gui.Parent = face
	local heading = Instance.new("TextLabel")
	heading.Name = "Title"
	heading.BackgroundTransparency = 1
	heading.Size = UDim2.new(1, 0, 0, 70)
	heading.Font = Enum.Font.FredokaOne
	heading.TextScaled = true
	heading.TextColor3 = Color3.fromRGB(255, 220, 90)
	heading.TextStrokeTransparency = 0
	heading.Text = title
	heading.Parent = gui
	local rows = Instance.new("TextLabel")
	rows.Name = "Rows"
	rows.BackgroundTransparency = 1
	rows.Position = UDim2.fromOffset(16, 80)
	rows.Size = UDim2.new(1, -32, 1, -90)
	rows.Font = Enum.Font.FredokaOne
	rows.TextSize = 38
	rows.TextXAlignment = Enum.TextXAlignment.Left
	rows.TextYAlignment = Enum.TextYAlignment.Top
	rows.TextColor3 = Color3.new(1, 1, 1)
	rows.TextStrokeTransparency = 0
	rows.Text = "Loading..."
	rows.Parent = gui
	model.Parent = folder
	return rows
end

-- The showcase dark tower (MapConfig.Showcase): the building's Legendary template with every upgrade set, full size,
-- on a stone plinth, and a sign in front: the Build icon and "Build your own!". Nobody owns it (no Owner attribute):
-- BuildingEffects treats it as another player's station, so its particles follow the distance rules. Skipped with a
-- warning while the template is missing.
local function showcaseTower()
	local spec = MapConfig.Showcase
	local building = BuildingConfig.Get(spec.Building)
	local templates = ServerStorage:FindFirstChild("BuildingTemplates")
	local tier = #BuildingConfig.StationMilestones
	local source = building and templates and templates:FindFirstChild(spec.Building)
	source = source and source:FindFirstChild("T" .. tier)
	if not source then
		warn(`[Plaza] no BuildingTemplates.{spec.Building}.T{tier}: no showcase tower`)
		return
	end
	local model = Instance.new("Model")
	model.Name = "Showcase"
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent -- (seen from the whole plaza, like the plaza itself)
	local ground = spot(spec.Radius, spec.Degrees, 0) -- (facing the plaza's centre)
	local stone, trim = Color3.fromRGB(48, 44, 62), Color3.fromRGB(255, 170, 0)
	local plinth = part(model, "Plinth", Vector3.new(spec.Plinth.Height, spec.Plinth.Radius * 2, spec.Plinth.Radius * 2),
		ground * CFrame.new(0, spec.Plinth.Height / 2, 0) * CFrame.Angles(0, 0, math.rad(90)), stone, Enum.Material.Slate, Enum.PartType.Cylinder)
	part(model, "PlinthStep", Vector3.new(spec.Plinth.Height * 0.5, spec.Plinth.Radius * 2 + 3, spec.Plinth.Radius * 2 + 3),
		ground * CFrame.new(0, spec.Plinth.Height * 0.25, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(70, 66, 86), Enum.Material.Slate, Enum.PartType.Cylinder)
	local glow = part(model, "PlinthTrim", Vector3.new(0.2, spec.Plinth.Radius * 2 + 0.4, spec.Plinth.Radius * 2 + 0.4),
		ground * CFrame.new(0, spec.Plinth.Height - 0.05, 0) * CFrame.Angles(0, 0, math.rad(90)), trim, Enum.Material.Neon, Enum.PartType.Cylinder)
	glow.CanCollide, glow.CanQuery = false, false
	-- the tower, with every upgrade set (its best look); a station's attributes, as PlotService sets them
	local buildings = Instance.new("Folder")
	buildings.Name = "Buildings"
	buildings.Parent = model
	local station = source:Clone()
	station.Name = spec.Building
	local pivot = ground * CFrame.new(0, spec.Plinth.Height, 0)
	station:PivotTo(pivot)
	local look = `{tier}:12345:false:true:false` -- (PlotService's look: "tier:upgrades:faded:template:fenced")
	station:SetAttribute("Look", look)
	station:SetAttribute("Owned", BuildingConfig.StationMilestones[tier])
	station:SetAttribute("Detail", BuildingConfig.MaxDetailLevel)
	station:SetAttribute("Faded", false)
	station:SetAttribute("Showcase", true)
	station.Parent = buildings
	model:SetAttribute("Look_" .. spec.Building, look)
	model:SetAttribute("Pivot_" .. spec.Building, pivot)
	-- the sign in front, toward the plaza: the Build icon and the line
	local sign = spec.Sign
	local board = part(model, "Sign", sign.Size, ground * CFrame.new(0, sign.Bottom + sign.Size.Y / 2, -sign.Out), Color3.fromRGB(40, 36, 56), Enum.Material.SmoothPlastic)
	for _, x in { -1, 1 } do
		part(model, "SignPost", Vector3.new(0.5, sign.Bottom + sign.Size.Y / 2, 0.5),
			ground * CFrame.new(x * (sign.Size.X / 2 - 0.8), (sign.Bottom + sign.Size.Y / 2) / 2, -sign.Out + 0.4), Color3.fromRGB(70, 66, 86), Enum.Material.Slate)
	end
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Sign"
	gui.Face = Enum.NormalId.Front
	gui.CanvasSize = Vector2.new(500, 500 * sign.Size.Y / sign.Size.X)
	gui.LightInfluence = 0
	gui.Parent = board
	local frame = Instance.new("Frame")
	frame.BackgroundColor3 = Color3.fromRGB(28, 24, 44)
	frame.Size = UDim2.fromScale(1, 1)
	frame.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Color, stroke.Thickness = trim, 6
	stroke.Parent = frame
	local icon = Instance.new("ImageLabel")
	icon.Name = "BuildIcon"
	icon.BackgroundTransparency = 1
	icon.Image = UITheme.Icons.Build
	icon.Size = UDim2.fromScale(0.3, 0.86)
	icon.Position = UDim2.fromScale(0.03, 0.07)
	icon.ScaleType = Enum.ScaleType.Fit
	icon.Parent = frame
	local label = Instance.new("TextLabel")
	label.Name = "Text"
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(0.64, 0.8)
	label.Position = UDim2.fromScale(0.34, 0.1)
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(255, 225, 120)
	label.TextStrokeTransparency = 0
	label.Text = sign.Text
	label.Parent = frame
	model.PrimaryPart = plinth
	model.Parent = Workspace
end

local function prompt(parent: BasePart, name: string, action: string, objectText: string)
	local p = Instance.new("ProximityPrompt")
	p.Name = name
	p.ActionText = action
	p.ObjectText = objectText
	p.MaxActivationDistance = 12
	p.RequiresLineOfSight = false
	p.Parent = parent
	return p
end

PlazaService.Boards = {} -- [board id] = the TextLabel its rows go in

function PlazaService.Start(boards)
	-- (a Persistent model: with streaming on, the plaza, its boards and chests stay loaded everywhere)
	folder = Instance.new("Model")
	folder.Name = "Plaza"
	folder.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	folder.Parent = Workspace
	part(folder, "Ground", Vector3.new(1, MapConfig.PlazaRadius * 2, MapConfig.PlazaRadius * 2),
		CFrame.new(0, MapConfig.Ground + 0.1, 0) * CFrame.Angles(0, 0, math.rad(90)), SNOW, Enum.Material.Snow, Enum.PartType.Cylinder)
	-- paths to every plot's open front
	for index = 1, MapConfig.PlotCount do
		local plotFront = MapConfig.PlotPoint(index, 0, MapConfig.PlotSize / 2, 0)
		local direction = Vector3.new(plotFront.X, 0, plotFront.Z).Unit
		local from = direction * (MapConfig.PlazaRadius - 2)
		local to = Vector3.new(plotFront.X, 0, plotFront.Z)
		local length = (to - from).Magnitude
		part(folder, "Path" .. index, Vector3.new(12, 0.4, length), CFrame.lookAt((from + to) / 2 + Vector3.new(0, MapConfig.Ground + 0.2, 0), to + Vector3.new(0, MapConfig.Ground + 0.2, 0)), PATH)
	end
	-- the leaderboards, between the paths
	for i, spec in boards do
		PlazaService.Boards[spec.Id] = board("Board" .. spec.Id, spec.Title, 157.5 + 45 * (i - 1))
	end
	-- the codes board
	local codes = part(folder, "CodesBoard", Vector3.new(12, 9, 1), spot(58, 22.5 + 45 * 6, 6), Color3.fromRGB(110, 70, 200), Enum.Material.SmoothPlastic)
	sign(codes, "CODES") -- (on the invisible Part, just in front of the kiosk's panel)
	prompt(codes, "CodesPrompt", "Enter a code", "Codes board")
	dressPart(codes, "CodesKiosk", spot(58, 22.5 + 45 * 6, 0))
	-- the chests
	local daily = part(folder, "DailyChest", Vector3.new(6, 4, 4), spot(50, 22.5 + 45 * 1, 2), Color3.fromRGB(120, 200, 255), Enum.Material.Ice)
	prompt(daily, "DailyPrompt", "Open", "Daily rewards")
	if dressPart(daily, "DailyChestStand", spot(50, 22.5 + 45 * 1, 0)) then
		floatingLabel(daily, "DAILY CHEST", 7)
	else
		sign(daily, "DAILY")
	end
	local group = part(folder, "GroupChest", Vector3.new(6, 4, 4), spot(50, 22.5 + 45 * 2, 2), Color3.fromRGB(255, 205, 80), Enum.Material.Foil)
	sign(group, "GROUP +10%")
	prompt(group, "GroupPrompt", "Check", "Group reward")
	-- a snow garden where the plaza's last gap between paths is (the VIP lounge stood here until 2026-11-29): snowy
	-- pines from the world's scenery, drifts and ice crystals, so the spot doesn't look empty
	snowGarden(spot(62, 22.5 + 45 * 7, 0))
	-- (no title sign over the spawn: the welcome arch was removed on 2026-11-30)
	showcaseTower()

	local gameEvent = ReplicatedStorage:WaitForChild("GameEvent") :: RemoteEvent
	ReplicatedStorage:WaitForChild("GoHome").OnServerEvent:Connect(function(player, destination)
		if destination ~= nil and destination ~= "Comet" then
			return
		end
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local now = os.clock()
		local arrival = if destination == "Comet" and cometArrival then cometArrival() else nil
		local ok = TeleportRules.Check({
			now = now,
			lastAt = lastHome[player],
			hasDestination = if destination == "Comet" then arrival ~= nil else PlotService.IndexOf(player) ~= nil,
			alive = humanoid ~= nil and root ~= nil and humanoid.Health > 0,
			jailed = PlayerEffects.Busy(player) == "jailed", -- (PLOT doesn't let a player out of the admin's jail early)
		}, GameConfig.Teleport.CooldownSeconds)
		if not ok then
			return
		end
		lastHome[player] = now
		local from = (root :: BasePart).Position
		local moved
		if arrival then
			-- (remember the way back: the spot they left if it was within tap range of their own block)
			local distance = PlotService.BlockDistance(player)
			local inRange = distance ~= nil and distance <= GameConfig.Taps.MaxDistance
			cometTrips[player] = { from = if inRange then (character :: Model):GetPivot() else nil, character = character }
			(character :: Model):PivotTo(arrival) -- (the plaza is always loaded: it's a Persistent model)
			moved = true
		else
			moved = PlotService.SendHome(player)
		end
		if moved and root and root.Parent then
			gameEvent:FireAllClients("Teleported", { UserId = player.UserId, From = from, To = root.Position })
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastHome[player] = nil
		cometTrips[player] = nil
	end)
end

function PlazaService.Prompt(name: string): ProximityPrompt?
	local found = folder and folder:FindFirstChild(name, true)
	return found
end

return PlazaService
