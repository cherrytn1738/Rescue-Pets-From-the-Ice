--[[
PlotService: the players' plots (docs/GAME_DESIGN.md, "Plot and map layout"). Server only.

 - Builds MapConfig.PlotCount plots in Workspace.Plots at start: the mound for the ice, eight numbered
   building pads, a low border wall open at the front and the entrance arch, as plain Parts that give the
   collision. Where the plot's own models are built (ServerStorage.PlotTemplates: the frozen ice stage, the
   ice-block walls, the ice gate with its name boards; tools/studio/build_templates.luau, ONLY = "Plot") they
   show instead and the Parts turn invisible; otherwise the Parts show (greybox).
 - The owner's name is on the two name boards beside the gate (SurfaceGuis, both faces).
 - Gives each joining player the first free plot (player attribute PlotIndex; the plot's attributes
   Owner (user id) and OwnerName) and frees it when they leave.
 - Shows each owned building on its pad, facing the ice: the real station for its tier (a clone of
   ServerStorage.BuildingTemplates.<Id>.T<tier>, built in Studio by tools/studio/build_templates.luau)
   with the upgrade part sets the player owns, shrunk to 60% and without its Neon glow once the next
   building up is owned, and a "Name x37" badge. A greybox stand-in is the fallback while a template
   is missing.
 - Plot.Block (a Folder) carries the ice block's attributes; every client draws the block from them
   (IceBlockView.client).
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local BlockRules = require(ReplicatedStorage.BlockRules)
local BuildingConfig = require(ReplicatedStorage.BuildingConfig)
local EconomyRules = require(ReplicatedStorage.EconomyRules)
local GameConfig = require(ReplicatedStorage.GameConfig)
local IceLooks = require(ReplicatedStorage.IceLooks)
local MapConfig = require(ReplicatedStorage.MapConfig)
local SwingRules = require(ReplicatedStorage.SwingRules)

local PlotService = {}

local SNOW = Color3.fromRGB(236, 244, 252)
local SNOW_SHADE = Color3.fromRGB(205, 222, 240)
local PAD = Color3.fromRGB(150, 170, 195)
local SIGN = Color3.fromRGB(60, 110, 170)
-- Greybox colours, one per building (stand-ins until the art is approved).
local STAND_IN_COLOURS = {
	IcePickPost = Color3.fromRGB(160, 120, 80),
	HeatLamp = Color3.fromRGB(255, 170, 60),
	ChiselMill = Color3.fromRGB(120, 150, 200),
	IceDrill = Color3.fromRGB(200, 200, 90),
	WreckingCrane = Color3.fromRGB(230, 180, 40),
	FlamethrowerTurret = Color3.fromRGB(220, 80, 50),
	LavaPump = Color3.fromRGB(200, 50, 30),
	SunMirrorTower = Color3.fromRGB(255, 230, 120),
}

local plotsFolder
local plots = {} -- [index] = Model
local owners = {} -- [index] = player
local listeners = {}

local function part(parent: Instance, name: string, size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Material = material or Enum.Material.Snow
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function label(parent: Instance, text: string, offset: Vector3, size: UDim2?): BillboardGui
	local gui = Instance.new("BillboardGui")
	gui.Name = "Label"
	gui.Size = size or UDim2.fromScale(10, 2.5) -- in studs, so it shrinks with distance like the world
	gui.StudsOffsetWorldSpace = offset
	gui.MaxDistance = 160
	gui.AlwaysOnTop = false
	gui.Parent = parent
	local text_ = Instance.new("TextLabel")
	text_.Name = "Text"
	text_.BackgroundTransparency = 1
	text_.Size = UDim2.fromScale(1, 1)
	text_.Font = Enum.Font.FredokaOne
	text_.TextScaled = true
	text_.TextColor3 = Color3.new(1, 1, 1)
	text_.TextStrokeTransparency = 0
	text_.Text = text
	text_.Parent = gui
	return gui
end

-- A station's name tag: small, and hidden until NameTags.client shows it (near the station, or your own plot).
local function nameTag(parent: Instance): BillboardGui
	local size = BuildingConfig.NameTags.Size
	local gui = label(parent, "", Vector3.zero, UDim2.fromScale(size.X, size.Y))
	gui.Enabled = false
	gui:SetAttribute("NameTag", true)
	return gui
end

-- The owner's name on one face of a name board.
local function nameText(board: BasePart, face: Enum.NormalId)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Name" .. face.Name
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0.4
	gui.MaxDistance = 300
	gui.Parent = board
	local text = Instance.new("TextLabel")
	text.Name = "Text"
	text.BackgroundTransparency = 1
	text.Position = UDim2.fromScale(0.05, 0.1)
	text.Size = UDim2.fromScale(0.9, 0.8)
	text.Font = Enum.Font.FredokaOne
	text.TextScaled = true
	text.TextColor3 = Color3.new(1, 1, 1)
	text.TextStrokeColor3 = Color3.fromRGB(70, 40, 20)
	text.TextStrokeTransparency = 0
	text.Text = "Free plot"
	text.Parent = gui
end

local function setOwnerText(plot: Model, text: string)
	for _, board in { plot.NameBoardLeft, plot.NameBoardRight } do
		for _, gui in board:GetChildren() do
			if gui:IsA("SurfaceGui") then
				gui.Text.Text = text
			end
		end
	end
end

-- The plot's own models (ServerStorage.PlotTemplates), shown over the plain Parts, which turn invisible and
-- keep the collision. A plain Part that stays visible (no model) carries RankColour, as the models' trims do.
local warnedLook = {}
local function look(name: string): Model?
	local folder = ServerStorage:FindFirstChild("PlotTemplates")
	local model = folder and folder:FindFirstChild(name)
	if not model and not warnedLook[name] then
		warnedLook[name] = true
		warn(`[Plot] no template PlotTemplates.{name}: showing the plain parts`)
	end
	return model
end

local function hide(p: BasePart)
	p.Transparency = 1
	p.CastShadow = false
end

-- Streaming (Workspace.StreamingEnabled): the plot Models and their folders (Block's attributes) always
-- reach every client; their parts stream by distance. The heavy looks (the plot's own models and every
-- station) are PersistentPerPlayer: always loaded for the plot's owner, and atomic for everyone else, so a
-- station streams in or out whole (its effects rebuild when it comes back: BuildingEffects.client).
local function streamLook(model: Model)
	model.ModelStreamingMode = Enum.ModelStreamingMode.PersistentPerPlayer
	model:SetAttribute("PlotLook", true)
end

local BADGE_MAX_HEIGHT = 14 -- (a station's name badge: at most this high, near eye level on a 40-80 stud tower)
local DARK_TOWER_BADGE_OUT = 3 -- studs past a dark tower's front name plate: its badge and Masterwork plate (clear of its front turrets)

-- Every station is published on its plot (the plot Model always replicates; a station streams in and out): the
-- attributes Look_<Id> (its look: "tier:upgrades:faded:template:fenced") and Pivot_<Id> (where it stands), so a
-- client can draw another plot's Legendary tower as its far version when the station isn't streamed in, and give it
-- its sky beam (BuildingEffects' tower slots): a tower is seen from the plaza.
local function publishStation(plot: Model, buildingId: string, station: Model?)
	plot:SetAttribute("Look_" .. buildingId, if station then station:GetAttribute("Look") else nil)
	plot:SetAttribute("Pivot_" .. buildingId, if station then station:GetPivot() else nil)
end

local function setLookOwner(plot: Model, player: any, add: boolean)
	if not (typeof(player) == "Instance" and player:IsA("Player")) then
		return -- (a debug dummy plot: nobody to keep it loaded for)
	end
	local list = plot:GetDescendants()
	table.insert(list, plot) -- (a station itself is one)
	for _, d in list do
		if d:IsA("Model") and d:GetAttribute("PlotLook") then
			pcall(if add then d.AddPersistentPlayer else d.RemovePersistentPlayer, d, player)
		end
	end
end

local function dress(model: Model, cf: CFrame)
	local border = model.Border
	local stage = look("PlotStage")
	if stage then
		local copy = stage:Clone()
		copy.Name = "Stage"
		copy:PivotTo(cf)
		streamLook(copy)
		copy.Parent = model
		hide(model.Mound)
		hide(model.MoundTop)
	end
	-- Walls overlap where they meet (the back corners, the front corners, and a neighbour plot's wall), and the
	-- same mesh at the same height there flickered: each wall sinks a different little way (at most 0.2 studs) into the ground.
	local SINK = { Back = 0, Left = 0.06, Right = 0.12, FrontLeft = 0.2, FrontRight = 0.2 }
	for _, name in { "Back", "Left", "Right", "FrontLeft", "FrontRight" } do
		local wall = border[name]
		local source = look(if string.sub(name, 1, 5) == "Front" then "PlotWallShort" else "PlotWallLong")
		if source then
			local at = cf:PointToObjectSpace(wall.Position)
			local turn = if name == "Left" or name == "Right" then CFrame.Angles(0, math.pi / 2, 0) else CFrame.identity
			local copy = source:Clone()
			copy.Name = name .. "Look"
			copy:PivotTo(cf * CFrame.new(at.X, -SINK[name], at.Z) * turn)
			streamLook(copy)
			copy.Parent = border
			hide(wall)
		else
			wall:SetAttribute("RankColour", true)
		end
	end
	local gate = look("PlotArch")
	if gate then
		local copy = gate:Clone()
		copy.Name = "ArchLook"
		copy:PivotTo(cf * CFrame.new(0, 0, MapConfig.PlotSize / 2))
		streamLook(copy)
		copy.Parent = border
		for _, name in { "ArchLeft", "ArchRight" } do
			hide(border[name])
			hide(border[name].Cap)
		end
		hide(model.Sign)
		hide(model.NameBoardLeft)
		hide(model.NameBoardRight)
	else
		border.ArchLeft:SetAttribute("RankColour", true)
		border.ArchRight:SetAttribute("RankColour", true)
	end
end

local function buildPlot(index: number): Model
	local cf = MapConfig.PlotCFrame(index)
	local size = MapConfig.PlotSize
	local model = Instance.new("Model")
	model.Name = "Plot" .. index
	model:SetAttribute("Index", index)
	model:SetAttribute("Owner", 0)
	model:SetAttribute("OwnerName", "")

	-- The floor: the place's snow terrain shows through (drifts and ice patches: MapConfig.PlotGround); the
	-- Base is an invisible floor just above it.
	local base = part(model, "Base", Vector3.new(size, 1, size), cf * CFrame.new(0, -0.3, 0), SNOW)
	base.Transparency = 1
	base.CastShadow = false
	model.PrimaryPart = base
	local footpath = MapConfig.PlotGround.Footpath
	local pathLength = size / 2 - footpath.FromZ
	part(model, "Footpath", Vector3.new(footpath.Width, 0.4, pathLength), cf * CFrame.new(0, 0.15, footpath.FromZ + pathLength / 2), footpath.Color)
	local mound = MapConfig.Mound
	part(model, "Mound", Vector3.new(mound.Size, mound.Height, mound.Size), cf * CFrame.new(0, mound.Height / 2, 0), SNOW_SHADE)
	part(model, "MoundTop", Vector3.new(mound.Size - 6, 1, mound.Size - 6), cf * CFrame.new(0, mound.Height + 0.5, 0), SNOW)

	-- The border: a low wall on three sides, and the front (+Z, toward the plaza) open in the middle.
	local border = Instance.new("Folder")
	border.Name = "Border"
	border.Parent = model
	local b = MapConfig.Border
	local half = size / 2
	part(border, "Back", Vector3.new(size, b.Height, b.Thickness), cf * CFrame.new(0, b.Height / 2, -half), SNOW_SHADE)
	part(border, "Left", Vector3.new(b.Thickness, b.Height, size), cf * CFrame.new(-half, b.Height / 2, 0), SNOW_SHADE)
	part(border, "Right", Vector3.new(b.Thickness, b.Height, size), cf * CFrame.new(half, b.Height / 2, 0), SNOW_SHADE)
	local side = (size - b.FrontGap) / 2
	part(border, "FrontLeft", Vector3.new(side, b.Height, b.Thickness), cf * CFrame.new(-half + side / 2, b.Height / 2, half), SNOW_SHADE)
	part(border, "FrontRight", Vector3.new(side, b.Height, b.Thickness), cf * CFrame.new(half - side / 2, b.Height / 2, half), SNOW_SHADE)

	-- The pads, numbered as in the doc.
	local pads = Instance.new("Folder")
	pads.Name = "Pads"
	pads.Parent = model
	for _, building in BuildingConfig.Buildings do
		local pad = building.Pad
		local p = part(pads, building.Id, Vector3.new(pad.Size, 0.4, pad.Size), cf * CFrame.new(pad.X, 0.4, pad.Z), PAD, Enum.Material.Slate)
		p:SetAttribute("PadIndex", pad.Index)
	end

	local stands = Instance.new("Folder")
	stands.Name = "Buildings"
	stands.Parent = model

	-- The entrance arch over the open front (its beam is "Sign"), and the owner's name boards beside it.
	local arch = MapConfig.Arch
	local top = arch.ClearHeight + arch.BeamHeight
	local postX = b.FrontGap / 2 + arch.PostSize / 2
	for _, sideX in { -1, 1 } do
		local post = part(border, sideX < 0 and "ArchLeft" or "ArchRight", Vector3.new(arch.PostSize, top, arch.PostSize), cf * CFrame.new(sideX * postX, top / 2, half), SIGN, Enum.Material.SmoothPlastic)
		part(post, "Cap", Vector3.new(arch.PostSize + 1, 1, arch.PostSize + 1), cf * CFrame.new(sideX * postX, top + 0.5, half), SNOW)
	end
	part(model, "Sign", Vector3.new(b.FrontGap + 2 * arch.PostSize, arch.BeamHeight, arch.BeamDepth), cf * CFrame.new(0, arch.ClearHeight + arch.BeamHeight / 2, half), SIGN, Enum.Material.SmoothPlastic)
	local board = arch.Board
	for _, sideX in { -1, 1 } do
		local nameBoard = part(model, if sideX < 0 then "NameBoardLeft" else "NameBoardRight", Vector3.new(board.Width, board.Height, 0.9),
			cf * CFrame.new(sideX * board.CentreX, board.Bottom + board.Height / 2, half), SIGN, Enum.Material.Wood)
		nameBoard.CanCollide, nameBoard.CanQuery, nameBoard.CanTouch = false, false, false
		for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
			nameText(nameBoard, face)
		end
	end
	dress(model, cf)

	local block = Instance.new("Folder")
	block.Name = "Block"
	block:SetAttribute("Present", false)
	block.Parent = model
	local anchor = Instance.new("Part")
	anchor.Name = "BlockAnchor" -- the centre of the mound top, where the block stands
	anchor.Anchored = true
	anchor.CanCollide, anchor.CanQuery, anchor.CanTouch = false, false, false
	anchor.Transparency = 1
	anchor.Size = Vector3.one
	anchor.CFrame = MapConfig.BlockBase(index)
	anchor.Parent = model

	model.Parent = plotsFolder
	return model
end

function PlotService.Start()
	plotsFolder = Instance.new("Folder")
	plotsFolder.Name = "Plots"
	plotsFolder.Parent = Workspace
	for index = 1, MapConfig.PlotCount do
		plots[index] = buildPlot(index)
	end
	Players.PlayerRemoving:Connect(PlotService.Release)
	-- (Players spawn in the plaza; the Home button and the guide line bring them here: PlazaService.)

	-- The far stations (BuildingTemplates.<Id>.T<tier>Far, low detail: tools/blender/buildings/far_versions.py) go to
	-- the clients as ReplicatedStorage.FarStations.<Id>_T<tier>: BuildingEffects shows one in place of another
	-- plot's station far away (EffectsConfig.Rules.FarDistance). Never in the Workspace from here.
	local templates = ServerStorage:FindFirstChild("BuildingTemplates")
	local far = Instance.new("Folder")
	far.Name = "FarStations"
	for _, building in if templates then templates:GetChildren() else {} do
		for _, model in building:GetChildren() do
			local tier = string.match(model.Name, "^T(%d)Far$")
			if tier and model:IsA("Model") then
				local copy = model:Clone()
				copy.Name = building.Name .. "_T" .. tier
				copy.Parent = far
			end
		end
	end
	far.Parent = ReplicatedStorage
end

-- Sends the player's character to their plot.
-- Moves the player to their plot, at their tool's strike distance from the ice, facing it (the PLOT button, debug
-- "Send to their plot"; ArrivalCFrame). Their
-- plot is streamed in around the spot first (it yields up to GameConfig.Teleport.StreamSeconds), so they never land in
-- an empty area. False without a plot or a character (or if the character changed while streaming).
function PlotService.SendHome(player: Player): boolean
	local index = PlotService.IndexOf(player)
	local character = player.Character
	if not index or not character then
		return false
	end
	local arrival = PlotService.ArrivalCFrame(index, player)
	pcall(function()
		player:RequestStreamAroundAsync(arrival.Position, GameConfig.Teleport.StreamSeconds)
	end)
	if player.Character ~= character or not character.Parent then
		return false
	end
	character:PivotTo(arrival)
	return true
end

-- Gives the player the first free plot. Returns its index, or nil when every plot is taken.
function PlotService.Assign(player: Player): number?
	for index = 1, MapConfig.PlotCount do
		if owners[index] == player then
			return index
		end
	end
	for index = 1, MapConfig.PlotCount do
		if not owners[index] then
			owners[index] = player
			local plot = plots[index]
			plot:SetAttribute("Owner", player.UserId)
			plot:SetAttribute("OwnerName", player.DisplayName)
			setOwnerText(plot, player.DisplayName .. "'s plot")
			setLookOwner(plot, player, true)
			player:SetAttribute("PlotIndex", index)
			for _, callback in listeners do
				task.spawn(callback, player, index)
			end
			return index
		end
	end
	warn("[Plots] no free plot for " .. player.Name)
	return nil
end

-- callback(player, index) runs whenever a player gets a plot.
function PlotService.OnAssigned(callback)
	table.insert(listeners, callback)
end

function PlotService.Release(player: Player)
	for index = 1, MapConfig.PlotCount do
		if owners[index] == player then
			owners[index] = nil
			local plot = plots[index]
			plot:SetAttribute("Owner", 0)
			plot:SetAttribute("OwnerName", "")
			setOwnerText(plot, "Free plot")
			plot.Buildings:ClearAllChildren()
			for _, building in BuildingConfig.Buildings do
				publishStation(plot, building.Id, nil)
			end
			setLookOwner(plot, player, false)
			local block = plot.Block
			for name in block:GetAttributes() do
				block:SetAttribute(name, nil)
			end
			block:SetAttribute("Present", false)
		end
	end
end

-- Studio performance tests and plaza screenshots (debug "Fill empty plots"): every free plot gets a dummy owner
-- with every building at 100 and every building upgrade (Masterworks), and a block holding `rarity` (level 400 in
-- layer 5 at crack stage 2 unless given). The dummy is a plain table, never a Player: nothing else treats it as
-- one. ClearDummies frees them again.
local dummies = {}
-- (owned: each building's count, 100 by default, or a count per building id (missing: none); its upgrades are as many
-- as that count has unlocked)
function PlotService.FillDummies(rarity: string, creatureId: string, level: number?, layer: number?, stage: number?, owned: (number | { [string]: number })?): number
	local filled = 0
	for index = 1, MapConfig.PlotCount do
		if owners[index] == nil then
			local dummy = { Name = "Dummy" .. index, DisplayName = "Dummy " .. index, UserId = -1000 - index }
			owners[index] = dummy
			dummies[index] = dummy
			local plot = plots[index]
			plot:SetAttribute("Owner", dummy.UserId)
			plot:SetAttribute("OwnerName", dummy.DisplayName)
			setOwnerText(plot, dummy.DisplayName)
			local data = { Buildings = {}, Upgrades = {} }
			for _, building in BuildingConfig.Buildings do
				local count = if type(owned) == "table" then owned[building.Id] or 0 else owned or 100
				if count <= 0 then
					continue
				end
				local upgrades = 0
				for _, milestone in BuildingConfig.StationMilestones do
					upgrades += if count >= milestone then 1 else 0
				end
				data.Buildings[building.Id] = count
				for upgrade = 1, upgrades do
					table.insert(data.Upgrades, building.Id .. "Upgrade" .. upgrade)
				end
			end
			PlotService.RefreshBuildings(dummy :: any, data)
			local block = plot.Block
			local state = { Present = true, Level = level or 400, Layer = layer or 5, CreatureId = creatureId, Rarity = rarity, Hp = 1e72, HpMax = 1.8e72, Stage = stage or 2, ArriveAt = 0 }
			for name, value in state do
				block:SetAttribute(name, value)
			end
			filled += 1
		end
	end
	return filled
end

function PlotService.ClearDummies(): number
	local cleared = 0
	for index, dummy in dummies do
		PlotService.Release(dummy :: any)
		dummies[index] = nil
		cleared += 1
	end
	return cleared
end

function PlotService.IndexOf(player: Player): number?
	for index, owner in owners do
		if owner == player then
			return index
		end
	end
	return nil
end

function PlotService.PlotOf(player: Player): Model?
	local index = PlotService.IndexOf(player)
	return index and plots[index]
end

function PlotService.Plot(index: number): Model?
	return plots[index]
end

-- Is the player's character standing in their own plot (with a little slack)?
function PlotService.InOwnPlot(player: Player): boolean
	local index = PlotService.IndexOf(player)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not index or not root then
		return false
	end
	local localPos = MapConfig.PlotCFrame(index):PointToObjectSpace(root.Position)
	local half = MapConfig.PlotSize / 2 + MapConfig.TapMargin
	return math.abs(localPos.X) <= half and math.abs(localPos.Z) <= half and localPos.Y > -10 and localPos.Y < 60
end

-- Half the footprint of the player's block (its size follows their block level: IceBlocks builds it the same way).
local function blockHalf(player: Player?): number
	local level = player and player:GetAttribute("BlockLevel")
	return BlockRules.Height(if type(level) == "number" then level else 1) * IceLooks.BlockWidthShare / 2
end

-- How far the player's character stands from their block's footprint, horizontally (SwingRules.FaceDistance): TapService
-- counts taps only from near it. Nil without a plot or a character.
function PlotService.BlockDistance(player: Player): number?
	local index = PlotService.IndexOf(player)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not index or not root or not root:IsA("BasePart") then
		return nil
	end
	local half = blockHalf(player)
	return SwingRules.FaceDistance(MapConfig.BlockBase(index):PointToObjectSpace(root.Position), half, half)
end

-- Where a player arrives in their plot: their held tool's strike distance in front of the ice (SwingRules.StrikeDistance:
-- the first tap swings in place), facing it, standing on the ground there.
function PlotService.ArrivalCFrame(index: number, player: Player?): CFrame
	local tool = player and player.Character and player.Character:FindFirstChild("IceTool")
	local family = tool and tool:GetAttribute("Family")
	local tier = tool and tool:GetAttribute("Tier")
	local strike = SwingRules.StrikeDistance(if type(family) == "string" then family else nil, if type(tier) == "number" then tier else nil)
	local z = blockHalf(player) + strike
	local up = MapConfig.PlotCFrame(index).UpVector
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local characters = {}
	for _, other in Players:GetPlayers() do
		if other.Character then
			table.insert(characters, other.Character)
		end
	end
	params.FilterDescendantsInstances = characters
	local above = MapConfig.PlotPoint(index, 0, z, 40)
	local hit = Workspace:Raycast(above, -up * 60, params)
	local ground = if hit then hit.Position else MapConfig.PlotPoint(index, 0, z, MapConfig.Mound.Height + 1)
	local spot = ground + up * 3.2 -- (the root above the ground: the hips' height and half the root)
	local ice = MapConfig.PlotPoint(index, 0, 0, 0)
	return CFrame.lookAt(spot, Vector3.new(ice.X, spot.Y, ice.Z))
end

-- The stations ---------------------------------------------------------------------------------

-- Which station tier a count of copies shows (1-5 at the StationMilestones; 0 below the first).
local function tierFor(owned: number): number
	local tier = 0
	for index, milestone in BuildingConfig.StationMilestones do
		if owned >= milestone then
			tier = index
		end
	end
	return tier
end

-- The real station for a building's tier, if its template has been built in Studio.
local warnedMissing = {}
local function template(id: string, tier: number): Model?
	local folder = ServerStorage:FindFirstChild("BuildingTemplates")
	local set = folder and folder:FindFirstChild(id)
	local model = set and set:FindFirstChild("T" .. tier)
	if not model and not warnedMissing[id .. tier] then
		warnedMissing[id .. tier] = true
		warn(`[Plot] no template BuildingTemplates.{id}.T{tier}: showing a stand-in`)
	end
	return model
end

-- Which of a building's five upgrades the player owns ({ [1..5] = true }) and a short key for them.
local function ownedUpgrades(data, id: string)
	local owned, key = {}, ""
	for index = 1, 5 do
		if table.find(data.Upgrades, id .. "Upgrade" .. index) then
			owned[index] = true
			key ..= index
		end
	end
	return owned, key
end

-- Where a station stands: on its pad's top, turned so its front (-Z) faces the ice in the middle.
local function padCFrame(plotCFrame: CFrame, pad): CFrame
	local at = Vector3.new(pad.X, 0.6, pad.Z)
	return plotCFrame * CFrame.lookAt(at, Vector3.new(0, 0.6, 0))
end

-- A clone of the tier's template with only the owned upgrade sets; faded ones shrink and stop glowing.
local function realStation(source: Model, upgrades, faded: boolean): Model
	local model = source:Clone()
	local sets = model:FindFirstChild("Upgrades")
	if sets then
		for index = 1, 5 do
			local set = sets:FindFirstChild("U" .. index)
			if set and not upgrades[index] then
				set:Destroy()
			end
		end
	end
	if faded then
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") and d.Material == Enum.Material.Neon then
				d.Material = Enum.Material.SmoothPlastic
			elseif d:IsA("SurfaceAppearance") then
				d:Destroy() -- (a dark tower's glow: build_templates' styleDarkTower)
			end
		end
		local scale = BuildingConfig.FadedScaleOf(model:GetAttribute("BuildingId"))
		if scale ~= 1 then
			model:ScaleTo(scale)
		end
	end
	return model
end

-- The fence ring the faded Ice Pick Posts become: posts round the ice, an invisible Root on the pad for the badge.
local function fenceStation(plotCFrame: CFrame, pad): Model
	local fence = BuildingConfig.Fence
	local model = Instance.new("Model")
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Anchored = true
	root.CanCollide, root.CanQuery, root.CanTouch = false, false, false
	root.Transparency = 1
	root.Size = Vector3.new(1, 0.2, 1)
	root.CFrame = plotCFrame * CFrame.new(pad.X, 0.6, pad.Z)
	root.Parent = model
	model.PrimaryPart = root
	model:SetAttribute("Fence", true)
	local source = template(fence.Building, 1)
	if not source then
		return model
	end
	local prefix = fence.Building .. "T1"
	for slot = 0, fence.Slots - 1 do
		local fromFront = math.min(slot, fence.Slots - slot)
		if fromFront <= fence.FrontGap then
			continue
		end
		local angle = slot / fence.Slots * math.pi * 2
		local post = Instance.new("Model")
		post.Name = "FencePost" .. slot
		for _, piece in source:GetChildren() do
			if piece:IsA("MeshPart") and table.find(fence.Parts, string.sub(piece.Name, #prefix + 1)) then
				local copy = piece:Clone()
				copy.CanCollide, copy.CanQuery = false, false
				copy.Parent = post
			end
		end
		post.WorldPivot = CFrame.identity
		post:ScaleTo(fence.Scale)
		local at = Vector3.new(math.sin(angle) * fence.Radius, 0.2, math.cos(angle) * fence.Radius)
		post:PivotTo(plotCFrame * CFrame.lookAt(at, Vector3.new(0, 0.2, 0)))
		post.Parent = model
	end
	return model
end

-- How big a building's stand-in is: its pad, a little bigger at each count milestone; taller for
-- buildings further up the list.
local function standInSize(building, order: number, owned: number): Vector3
	local milestones = tierFor(owned)
	local footprint = building.Pad.Size * (0.45 + 0.1 * milestones)
	local height = (3 + order * 1.6) * (0.8 + 0.12 * milestones)
	return Vector3.new(footprint, height, footprint)
end

-- Debug (Studio: "Building attacks: show all"): the player's stations all shown unfaded, whatever is owned above them,
-- until switched off or the player leaves.
local showAll = setmetatable({}, { __mode = "k" })
function PlotService.SetShowAll(player: Player, on: boolean)
	showAll[player] = if on then true else nil
end

-- Redraws the player's stations from their save. A station is rebuilt only when its look changes
-- (tier, owned upgrade sets, faded); otherwise just its badge and attributes update.
function PlotService.RefreshBuildings(player: Player, data)
	local index = PlotService.IndexOf(player)
	if not index then
		return
	end
	local folder = plots[index].Buildings
	local cf = MapConfig.PlotCFrame(index)
	-- the highest building owned: everything below it fades (shrinks to 60%)
	local topOrder = 0
	for order, building in BuildingConfig.Buildings do
		if (data.Buildings[building.Id] or 0) > 0 then
			topOrder = order
		end
	end
	for order, building in BuildingConfig.Buildings do
		local owned = data.Buildings[building.Id] or 0
		local station = folder:FindFirstChild(building.Id)
		if owned <= 0 then
			if station then
				station:Destroy()
			end
			publishStation(plots[index], building.Id, nil)
			continue
		end
		local tier = tierFor(owned)
		local faded = not showAll[player] and BuildingConfig.Fades(building.Id, tier, order, topOrder) -- (a dark tower never fades)
		local upgrades, upgradeKey = ownedUpgrades(data, building.Id)
		local source = template(building.Id, tier)
		local fenced = faded and building.Id == BuildingConfig.Fence.Building
		local look = `{tier}:{upgradeKey}:{faded}:{source ~= nil}:{fenced}`
		if station and station:GetAttribute("Look") ~= look then
			station:Destroy()
			station = nil
		end
		local height
		if fenced then
			if not station then
				station = fenceStation(cf, building.Pad)
				station.Name = building.Id
				station:SetAttribute("Look", look)
				nameTag(station.PrimaryPart)
				streamLook(station)
				station.Parent = folder
				setLookOwner(station, player, true)
			end
			height = 2
		elseif source then
			if not station then
				station = realStation(source, upgrades, faded)
				station.Name = building.Id
				station:SetAttribute("Look", look)
				nameTag(station.PrimaryPart)
				station:PivotTo(padCFrame(cf, building.Pad))
				streamLook(station)
				station.Parent = folder
				setLookOwner(station, player, true)
			end
			-- (a template whose long arm reaches above it, the Wrecking Crane's boom, carries its own BodyHeight)
			height = (source:GetAttribute("BodyHeight") or source:GetExtentsSize().Y) * (if faded then BuildingConfig.FadedScaleOf(building.Id) else 1)
		else
			local size = standInSize(building, order, owned) * (if faded then BuildingConfig.FadedScaleOf(building.Id) else 1)
			if not station then
				station = part(folder, building.Id, size, CFrame.identity, STAND_IN_COLOURS[building.Id], Enum.Material.SmoothPlastic)
				station.CanCollide = false
				station:SetAttribute("Look", look)
				nameTag(station)
			end
			station.Size = size
			station.CFrame = cf * CFrame.new(building.Pad.X, 0.6 + size.Y / 2, building.Pad.Z)
			height = size.Y / 2 -- (the badge sits on the stand-in's centre)
		end
		publishStation(plots[index], building.Id, if station:IsA("Model") then station else nil)
		local badge = if station:IsA("Model") then station.PrimaryPart.Label else station.Label
		local detail = EconomyRules.DetailLevel(data, building.Id)
		-- a dark tower is solid stone round its axis: its badge and Masterwork plate stand in front of it, over the gold
		-- name plate at its foot (the station's NamePlate attachment), not inside its walls
		local forward = Vector3.zero
		local namePlate = station:IsA("Model") and not faded and BuildingConfig.DarkTowers[building.Id]
			and tier >= #BuildingConfig.StationMilestones and station.PrimaryPart:FindFirstChild("NamePlate")
		if namePlate and namePlate:IsA("Attachment") then
			-- (StudsOffsetWorldSpace is in the adornee's own axes, the Root's: its front is -Z)
			forward = Vector3.new(namePlate.Position.X, 0, namePlate.Position.Z - DARK_TOWER_BADGE_OUT)
		end
		-- (a Legendary tower is 40-80 studs tall: its badge stays near eye level, not at its top)
		badge.StudsOffsetWorldSpace = forward + Vector3.new(0, math.min(height + 2, BADGE_MAX_HEIGHT), 0)
		-- a star per building upgrade (docs/GAME_DESIGN.md: "add a star to its badge"); a Masterwork says so
		local stars = EconomyRules.BuildingUpgradeCount(data, building.Id)
		local masterwork = detail >= BuildingConfig.MaxDetailLevel
		badge.Text.Text = `{building.Name} ×{owned}` .. (if stars > 0 then " " .. string.rep("★", stars) else "")
			.. (if masterwork then " MASTERWORK" else "")
		-- the Masterwork's name plate: the owner's name, on a gold plate at the foot of the station
		local holder = if station:IsA("Model") then station.PrimaryPart else station
		local plate = holder:FindFirstChild("MasterworkPlate")
		if masterwork and not plate then
			plate = Instance.new("BillboardGui")
			plate.Name = "MasterworkPlate"
			plate.Size = UDim2.fromScale(9, 1.4)
			plate.MaxDistance = 70
			plate.LightInfluence = 0
			local back = Instance.new("TextLabel")
			back.Name = "Text"
			back.Size = UDim2.fromScale(1, 1)
			back.BackgroundColor3 = Color3.fromRGB(120, 80, 10)
			back.BackgroundTransparency = 0.2
			back.TextColor3 = Color3.fromRGB(255, 220, 110)
			back.TextStrokeTransparency = 0.2
			back.Font = Enum.Font.FredokaOne
			back.TextScaled = true
			back.Text = `{player.DisplayName}'s Masterwork`
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(0.3, 0)
			corner.Parent = back
			back.Parent = plate
			plate.Parent = holder
		elseif not masterwork and plate then
			plate:Destroy()
		end
		if plate and plate.Parent then
			plate.StudsOffsetWorldSpace = forward + Vector3.new(0, 1.5, 0)
		end
		station:SetAttribute("Owned", owned)
		station:SetAttribute("Detail", detail)
		station:SetAttribute("Faded", faded)
	end
end

return PlotService
