--[[
DecorService: the Christmas decorations (docs/GAME_DESIGN.md, "Christmas event"). Server only. They are the world's
seasonal set (WorldDressingConfig.Seasonal): while it shows (WorldDressingService.SeasonalShown: the set is On and the
event is on; one switch in the config takes them all down for the January update), Workspace.Christmas holds:
 - Plaza (a Persistent model, like the plaza): the giant tree in the middle (with an invisible collider), a candy cane
   on each side of every path's entrance, present stacks and decorated pines round the rim (their places:
   WorldDressingConfig.Seasonal.Christmas) and the ribbons on the leaderboard boards, the codes kiosk and the daily
   chest (each in its model's own frame, so it is pivoted to that model). The tree's star carries one PointLight and its base another (the event's only real
   lights); ChristmasLights.client dims them, and every bulb, by day.
 - Plot<i> (one Atomic model per plot, streamed with distance): the string lights on the plot's walls and gate, and
   the gate's wreaths, each pivoted to the wall or arch look it belongs to.
 While the tree stands, the spawn moves out from under it (Seasonal.Christmas.SpawnAt) and back when the event ends.
 Templates: ServerStorage.ChristmasTemplates (tools/studio/build_templates.luau, ONLY = "Christmas", from
 tools/blender/christmas_decor.py). A missing one is skipped with a warning; without any, nothing is built.
 When the set stops showing, Workspace.Christmas is destroyed and the spawn goes back: nothing is left in the world.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local EventConfig = require(ReplicatedStorage.EventConfig)
local MapConfig = require(ReplicatedStorage.MapConfig)
local WorldDressingConfig = require(ReplicatedStorage.WorldDressingConfig)
local WorldDressingService = require(script.Parent.WorldDressingService)

local DecorService = {}

local EVENT = EventConfig.Christmas
local DECOR = WorldDressingConfig.Seasonal.Christmas -- (where the props stand)
local FOLDER_NAME = "Christmas"
-- which decoration goes on which of the plot's looks (PlotService.dress names them)
local PLOT_PIECES = {
	BackLook = "WallLightsLong", LeftLook = "WallLightsLong", RightLook = "WallLightsLong",
	FrontLeftLook = "WallLightsShort", FrontRightLook = "WallLightsShort", ArchLook = "GateDecor",
}
local RIBBONS = { -- the plaza's models (PlazaService) and their ribbons
	{ Find = "Board", Look = "Look", Ribbon = "BoardRibbon" }, -- every leaderboard (Board<Id>.Look)
	{ Find = "CodesKiosk", Ribbon = "KioskRibbon" },
	{ Find = "DailyChestStand", Ribbon = "ChestRibbon" },
}

local spawnHome = nil -- the spawn's own CFrame while it has moved
local warned = {}

local function template(name: string): Model?
	local folder = ServerStorage:FindFirstChild("ChristmasTemplates")
	local found = folder and folder:FindFirstChild(name)
	if not found then
		if not warned[name] then
			warned[name] = true
			warn(`[Decor] ServerStorage.ChristmasTemplates.{name} is missing: it isn't shown`)
		end
		return nil
	end
	return found
end

local function place(name: string, cframe: CFrame, parent: Instance): Model?
	local source = template(name)
	if not source then
		return nil
	end
	local copy = source:Clone()
	copy:PivotTo(cframe)
	copy.Parent = parent
	return copy
end

-- A spot on the plaza: radius, degrees (0 = +Z), the model's front facing the centre, turned `turn` degrees more.
local function spot(radius: number, degrees: number, turn: number?): CFrame
	local a = math.rad(degrees)
	local position = Vector3.new(math.sin(a) * radius, MapConfig.Ground, math.cos(a) * radius)
	return CFrame.lookAt(position, Vector3.new(0, MapConfig.Ground, 0)) * CFrame.Angles(0, math.rad(turn or 0), 0)
end

local function light(part: BasePart, settings, name: string)
	local pointLight = Instance.new("PointLight")
	pointLight.Name = name
	pointLight.Brightness = settings.Brightness
	pointLight.Range = settings.Range
	pointLight.Color = settings.Color
	pointLight.Shadows = false
	pointLight:SetAttribute("NightBrightness", settings.Brightness)
	pointLight:SetAttribute("DayBrightness", settings.DayBrightness)
	pointLight.Parent = part
end

local function buildPlaza(root: Folder)
	local plaza = Instance.new("Model")
	plaza.Name = "Plaza"
	plaza.ModelStreamingMode = Enum.ModelStreamingMode.Persistent -- (like the plaza itself)
	local centre = CFrame.new(0, MapConfig.Ground, 0)
	local tree = place("ChristmasTree", centre, plaza)
	if tree then
		local collider = Instance.new("Part")
		collider.Name = "TreeCollider"
		collider.Shape = Enum.PartType.Cylinder
		collider.Size = Vector3.new(DECOR.TreeCollider.Height, DECOR.TreeCollider.Radius * 2, DECOR.TreeCollider.Radius * 2)
		collider.CFrame = centre * CFrame.new(0, DECOR.TreeCollider.Height / 2, 0) * CFrame.Angles(0, 0, math.rad(90))
		collider.Anchored, collider.CanCollide, collider.CanQuery, collider.CanTouch = true, true, false, false
		collider.Transparency = 1
		collider.CastShadow = false
		collider.Parent = tree
		local star = tree:FindFirstChild("ChristmasTreeStarGlow")
		if star and star:IsA("BasePart") then
			light(star, EVENT.Lights.Star, "StarLight")
		end
		local base = Instance.new("Part")
		base.Name = "BaseLight"
		base.Size = Vector3.one
		base.Transparency = 1
		base.Anchored, base.CanCollide, base.CanQuery, base.CanTouch = true, false, false, false
		base.CFrame = centre * CFrame.new(0, 6, 0)
		base.Parent = tree
		light(base, EVENT.Lights.Base, "BaseLight")
	end
	-- the candy canes: one each side of every path's entrance
	for index = 1, MapConfig.PlotCount do
		local pathDegrees = (index - 1) * 360 / MapConfig.PlotCount
		for _, side in { -1, 1 } do
			place("CandyCane", spot(DECOR.CaneRadius, pathDegrees + side * DECOR.CaneDegrees, side * 70), plaza)
		end
	end
	for _, prop in DECOR.Props do
		place(prop.Model, spot(prop.Radius, prop.Degrees, prop.Turn), plaza)
	end
	-- the ribbons, each pivoted to its model
	local plazaFolder = Workspace:FindFirstChild("Plaza")
	if plazaFolder then
		for _, ribbon in RIBBONS do
			for _, child in plazaFolder:GetChildren() do
				local target = nil
				if ribbon.Look and string.sub(child.Name, 1, #ribbon.Find) == ribbon.Find then
					target = child:FindFirstChild(ribbon.Look)
				elseif child.Name == ribbon.Find then
					target = child
				end
				if target and target:IsA("Model") then
					place(ribbon.Ribbon, target:GetPivot(), plaza)
				end
			end
		end
	end
	plaza.Parent = root
end

local function buildPlots(root: Folder)
	local plots = Workspace:FindFirstChild("Plots")
	if not plots then
		return
	end
	for _, plot in plots:GetChildren() do
		local border = plot:FindFirstChild("Border")
		if not border then
			continue
		end
		local decor = Instance.new("Model")
		decor.Name = plot.Name
		decor.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
		for lookName, piece in PLOT_PIECES do
			local look = border:FindFirstChild(lookName)
			if look and look:IsA("Model") then
				place(piece, look:GetPivot(), decor)
			end
		end
		decor.Parent = root
	end
end

local function moveSpawn(away: boolean)
	local spawnLocation = Workspace:FindFirstChildOfClass("SpawnLocation")
	if not spawnLocation then
		return
	end
	if away and not spawnHome then
		spawnHome = spawnLocation.CFrame
		-- (facing the tree, so a new arrival sees it first)
		spawnLocation.CFrame = CFrame.lookAt(DECOR.SpawnAt, Vector3.new(0, DECOR.SpawnAt.Y, 0))
	elseif not away and spawnHome then
		spawnLocation.CFrame = spawnHome
		spawnHome = nil
	end
end

local function build()
	local old = Workspace:FindFirstChild(FOLDER_NAME)
	if old then
		old:Destroy()
	end
	if not ServerStorage:FindFirstChild("ChristmasTemplates") then
		warn("[Decor] ServerStorage.ChristmasTemplates is missing: no Christmas decorations")
		return
	end
	local root = Instance.new("Folder")
	root.Name = FOLDER_NAME
	buildPlaza(root)
	buildPlots(root)
	root.Parent = Workspace
	if root.Plaza:FindFirstChild("ChristmasTree") then
		moveSpawn(true)
	end
	print(`[Decor] Christmas decorations up ({#root:GetDescendants()} instances)`)
end

local function clear()
	local old = Workspace:FindFirstChild(FOLDER_NAME)
	if old then
		old:Destroy()
		print("[Decor] Christmas decorations taken down")
	end
	moveSpawn(false)
end

-- The Present Block's bow and tag go where the clients draw the blocks (IceBlockLook), whether or not the event is on
-- (they are small, and a block wrapped just as the event starts needs them at once).
local CLIENT_PIECES = { "PresentBow", "PresentTag" }
local function shareClientPieces()
	local source = ServerStorage:FindFirstChild("ChristmasTemplates")
	if not source or ReplicatedStorage:FindFirstChild("ChristmasTemplates") then
		return
	end
	local shared = Instance.new("Folder")
	shared.Name = "ChristmasTemplates"
	for _, name in CLIENT_PIECES do
		local piece = source:FindFirstChild(name)
		if piece then
			piece:Clone().Parent = shared
		end
	end
	shared.Parent = ReplicatedStorage
end

function DecorService.Start()
	shareClientPieces()
	WorldDressingService.OnSeasonalChanged(function(shown)
		if shown then
			build()
		else
			clear()
		end
	end)
	if WorldDressingService.SeasonalShown() then
		build()
	end
end

return DecorService
