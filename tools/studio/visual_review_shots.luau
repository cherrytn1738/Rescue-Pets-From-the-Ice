--[[
visual_review_shots.luau: every shot of the visual review set (store-assets/visual-review/), as setups
that put the game in the right state, hold the camera and stage the UI. Client side, in Play (solo
Play as the developer: the debug menu works and every pass is owned).

Normally run by `python tools/visual_review.py` (it substitutes SHOT and SIZE, clicks what a shot
asks for, takes the screenshot, crops it and saves it as JPG). By hand, in the command bar on the
CLIENT: set SHOT to a shot name (e.g. "buildings/HeatLamp_T3") and SIZE to "desktop", "844x390",
"667x375" (phones), or "1920x1080", "1366x768" (the gamepad shots: a PC monitor), run it, then look or take a screenshot. SHOT = "?list" returns every shot (JSON);
"?prepare:<category>" sets up a category's starting state; "?cleanup" gives the camera and UI back.

Each shot: Name ("<category>/<file name>"), Sizes (default desktop only), Run(ctx) which sets the scene
and may return { Clicks = { instance paths under the player's PlayerGui, clicked in order },
Close = { paths clicked after the shot }, Wait = seconds before the capture }.
The desktop shot lays the UI out in a 16:9 region at the top left of the viewport (StudioScreenSize)
and turns the camera so its target sits in the middle of that region; the helper crops and scales it
to 1920x1080. A pretend screen gets the touch layout (UIKit.TouchLayout), so on a viewport that is
already 16:9 (the Device Simulator on HD 1080 at Actual Resolution, set in Edit before Play) the
desktop shot sets none and shows the real PC layout. Phone sizes lay the UI out at exactly that size
at the top left.
]]
local SHOT = "%SHOT%"
local SIZE = "%SIZE%"

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")

local BuildingConfig = require(ReplicatedStorage.BuildingConfig)
local CreatureConfig = require(ReplicatedStorage.CreatureConfig)
local SwingConfig = require(ReplicatedStorage.SwingConfig)
local UpgradeConfig = require(ReplicatedStorage.UpgradeConfig)
local MapConfig = require(ReplicatedStorage.MapConfig)
local PetLooks = require(ReplicatedStorage.Pets.PetLooks)
local PetRules = require(ReplicatedStorage.PetRules)

local me = Players.LocalPlayer
local camera = workspace.CurrentCamera

-- Helpers ----------------------------------------------------------------------------------------

local function dbg(action: string, args)
	-- the debug menu refuses requests closer than DebugConfig.RequestCooldownSeconds (0.1 s): keep a gap
	local last = me:GetAttribute("VisualReviewDebugAt") or 0
	local gap = 0.25 - (os.clock() - last)
	if gap > 0 then
		task.wait(gap)
	end
	me:SetAttribute("VisualReviewDebugAt", os.clock())
	local ok, result = pcall(function()
		return ReplicatedStorage.DebugRequest:InvokeServer("Run", { Action = action, Target = me.UserId, Args = args or {}, Confirmed = true })
	end)
	if not ok or type(result) ~= "table" or result.ok == false then
		warn(`[VisualReview] {action} failed: {if ok and type(result) == "table" then tostring(result.message) else tostring(result)}`)
	end
	return result
end

-- Reduced effects on or off: SaveSettings takes the whole settings (both volumes too) and at most one save every
-- 0.5 s, so it sends the player's own volumes back and waits for the save to land.
local function setReduced(on: boolean)
	local settings = { Music = 0.5, Sounds = 0.8, ReducedEffects = on }
	local ok, progress = pcall(HttpService.JSONDecode, HttpService, me:GetAttribute("Progress") or "")
	if ok and type(progress) == "table" and type(progress.Settings) == "table" then
		settings.Music = tonumber(progress.Settings.Music) or settings.Music
		settings.Sounds = tonumber(progress.Settings.Sounds) or settings.Sounds
		settings.AutoEquip = progress.Settings.AutoEquip
	end
	task.wait(0.6)
	ReplicatedStorage.SaveSettings:FireServer(settings)
	task.wait(0.8)
end

local function plotIndex(): number
	return me:GetAttribute("PlotIndex") or 1
end
local function plotPoint(x: number, z: number, y: number?): Vector3
	return MapConfig.PlotPoint(plotIndex(), x, z, y)
end
local function root(): BasePart?
	return me.Character and me.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
end
local function waitFor(check: () -> boolean, seconds: number)
	local deadline = os.clock() + seconds
	while os.clock() < deadline and not check() do
		task.wait(0.1)
	end
	return check()
end

local function regionSize(): Vector2
	local vp = camera.ViewportSize
	local w, h = string.match(SIZE, "^(%d+)x(%d+)$")
	if w then
		return Vector2.new(tonumber(w), tonumber(h)) -- (a phone, or a PC monitor for the gamepad shots: needs a viewport
		-- at least this big, e.g. Studio's Device Simulator on HD 1080, Fit to Window)
	end
	return Vector2.new(math.floor(vp.Y * 16 / 9), vp.Y)
end

-- Hides name tags, the debug and admin buttons, the Studio screen edge (and the tutorial, the HUD
-- when asked) every frame, so nothing new sneaks back in.
local staging = { hud = true, tutorial = false, banners = true, tools = false }
local stageNumber = nil -- (this run's staging step; an older run's step lets go once the number moves on: a render
-- step can only be unbound by the script that bound it, and every run of this file is its own script)
local function stage()
	-- a desktop shot on a viewport that is already 16:9 (the Device Simulator on HD 1080 at Actual Resolution) lays out
	-- as the real screen: a pretend screen (StudioScreenSize) would switch the HUD to the touch layout
	local vp = camera.ViewportSize
	local real16x9 = SIZE == "desktop" and math.abs(vp.X - math.floor(vp.Y * 16 / 9)) <= 1
	workspace:SetAttribute("StudioScreenSize", if real16x9 then nil else regionSize())
	if stageNumber then
		pcall(function()
			RunService:UnbindFromRenderStep("VisualReviewStage" .. stageNumber)
		end)
	end
	stageNumber = (workspace:GetAttribute("VisualReviewStaging") or 0) + 1
	workspace:SetAttribute("VisualReviewStaging", stageNumber)
	local mine = stageNumber
	RunService:BindToRenderStep("VisualReviewStage" .. mine, Enum.RenderPriority.Last.Value, function()
		if workspace:GetAttribute("VisualReviewStaging") ~= mine then
			RunService:UnbindFromRenderStep("VisualReviewStage" .. mine)
			return
		end
		for _, player in Players:GetPlayers() do
			local character = player.Character
			if character then
				for _, d in character:GetDescendants() do
					if d:IsA("BillboardGui") and (d.Name == "NameTag" or d.Name == "RankTag") then
						d.Enabled = false
					end
				end
			end
		end
		for _, gui in me.PlayerGui:GetChildren() do
			if gui:IsA("ScreenGui") then
				local name = gui.Name
				if string.find(name, "Debug") or string.find(name, "Admin") then
					gui.Enabled = staging.tools
				elseif string.find(name, "Tutorial") then
					gui.Enabled = staging.tutorial
				elseif not staging.hud and (name ~= "Banners" or not staging.banners) then
					-- model shots: nothing on screen but the big moments (marked so cleanup turns it back on)
					if gui.Enabled then
						gui:SetAttribute("VisualReviewHidden", true)
					end
					gui.Enabled = false
				elseif gui:GetAttribute("VisualReviewHidden") then
					gui.Enabled = true
					gui:SetAttribute("VisualReviewHidden", nil)
				end
				local edge = gui:FindFirstChild("StudioScreenEdge", true)
				if edge then
					edge.Visible = false
				end
			end
		end
	end)
end

-- Holds the camera at `from` looking at `at`, turned so `at` sits in the middle of the shot's region.
-- Each hold gets a number (the client's Workspace attribute VisualReviewCameraHold). Every run of this file is its own
-- script, and RunService only unbinds a render step from the script that bound it, so an old hold unbinds itself once
-- the number moves on (a new hold, freeCamera, ?cleanup).
local function newHold(): () -> boolean
	local number = (workspace:GetAttribute("VisualReviewCameraHold") or 0) + 1
	workspace:SetAttribute("VisualReviewCameraHold", number)
	return function()
		if workspace:GetAttribute("VisualReviewCameraHold") == number then
			return true
		end
		RunService:UnbindFromRenderStep("VisualReviewCamera" .. number)
		return false
	end
end

local function hold(from: Vector3, at: Vector3, fov: number?)
	fov = fov or 55
	local current = newHold()
	RunService:BindToRenderStep("VisualReviewCamera" .. workspace:GetAttribute("VisualReviewCameraHold"), Enum.RenderPriority.Last.Value, function()
		if not current() then
			return
		end
		local vp = camera.ViewportSize
		local region = regionSize()
		local focal = (vp.Y / 2) / math.tan(math.rad(fov) / 2)
		local yaw = -math.atan((vp.X / 2 - region.X / 2) / focal)
		local pitch = -math.atan((vp.Y / 2 - region.Y / 2) / focal) -- (down: the region is the viewport's top-left)
		camera.CameraType = Enum.CameraType.Scriptable
		camera.FieldOfView = fov
		camera.CFrame = CFrame.lookAt(from, at) * CFrame.Angles(pitch, yaw, 0)
	end)
end

-- Follows the character: offset in the root's space, looking at a point in the root's space.
local function follow(offset: Vector3, lookOffset: Vector3, fov: number?)
	fov = fov or 50
	local current = newHold()
	RunService:BindToRenderStep("VisualReviewCamera" .. workspace:GetAttribute("VisualReviewCameraHold"), Enum.RenderPriority.Last.Value, function()
		if not current() then
			return
		end
		local r = root()
		if not r then
			return
		end
		local vp = camera.ViewportSize
		local region = regionSize()
		local focal = (vp.Y / 2) / math.tan(math.rad(fov) / 2)
		local yaw = -math.atan((vp.X / 2 - region.X / 2) / focal)
		local pitch = -math.atan((vp.Y / 2 - region.Y / 2) / focal) -- (down: the region is the viewport's top-left)
		local base = CFrame.new(r.Position) * CFrame.Angles(0, select(2, r.CFrame:ToOrientation()), 0)
		camera.CameraType = Enum.CameraType.Scriptable
		camera.FieldOfView = fov
		camera.CFrame = CFrame.lookAt(base:PointToWorldSpace(offset), base:PointToWorldSpace(lookOffset)) * CFrame.Angles(pitch, yaw, 0)
	end)
end

local function freeCamera()
	newHold() -- (the old hold lets go)
	camera.CameraType = Enum.CameraType.Custom
	task.delay(0.3, function() -- (MCP puts the CameraType back when the script ends: again just after)
		camera.CameraType = Enum.CameraType.Custom
	end)
end

-- Stands the character somewhere, facing a point (it stays: the character is anchored by the root).
local function standAt(position: Vector3, facing: Vector3)
	local r = root()
	if r then
		r.Anchored = false
		r.CFrame = CFrame.lookAt(position, Vector3.new(facing.X, position.Y, facing.Z))
		r.AssemblyLinearVelocity = Vector3.zero
		task.wait(0.3)
		r.Anchored = true
	end
end
local function release()
	local r = root()
	if r then
		r.Anchored = false
	end
end

-- (the server takes one PLOT teleport per GameConfig.Teleport.CooldownSeconds: wait out the last one first)
local function teleportReady()
	local cooldown = require(ReplicatedStorage.GameConfig).Teleport.CooldownSeconds + 0.2
	local gap = cooldown - (os.clock() - (me:GetAttribute("VisualReviewHomeAt") or -100))
	if gap > 0 then
		task.wait(gap)
	end
	me:SetAttribute("VisualReviewHomeAt", os.clock())
end
local function home()
	release()
	teleportReady()
	ReplicatedStorage.GoHome:FireServer()
	task.wait(1.5)
end

-- The UI shots' background: the player's own plot from behind the tapping spot, as in play.
local function uiCamera()
	hold(MapConfig.PlotPoint(me:GetAttribute("PlotIndex") or 1, 6, 46, 15), MapConfig.PlotPoint(me:GetAttribute("PlotIndex") or 1, 0, 2, 5), 60)
end

local function progress()
	local ok, data = pcall(HttpService.JSONDecode, HttpService, me:GetAttribute("Progress") or "")
	return if ok and type(data) == "table" then data else {}
end

local function pets(): { any }
	return progress().Pets or {}
end

-- Equips exactly these pet uids (in order).
local function equipOnly(uids: { string })
	local data = progress()
	for _, uid in data.Equipped or {} do
		ReplicatedStorage.PetRequest:InvokeServer("Unequip", uid)
		task.wait(0.2)
	end
	for _, uid in uids do
		ReplicatedStorage.PetRequest:InvokeServer("Equip", uid)
		task.wait(0.2)
	end
end

local function petOf(creatureId: string, golden: boolean)
	for _, pet in pets() do
		if pet.CreatureId == creatureId and (pet.Golden == true) == golden then
			return pet
		end
	end
	dbg("GivePet", { Creature = creatureId, Golden = if golden then "On" else "Off" })
	task.wait(0.6)
	for _, pet in pets() do
		if pet.CreatureId == creatureId and (pet.Golden == true) == golden then
			return pet
		end
	end
	return nil
end

local function guiPath(relative: string): string
	return `game.Players.{me.Name}.PlayerGui.{relative}`
end
local function menu(name: string): string
	if name == "Plot" then
		return guiPath("HUD.Root.PlotHolder.PlotButton") -- (the big button at the bottom middle)
	end
	return guiPath(`HUD.Root.Menu.Grid.{name}Button`)
end
local function closeOf(window: string): string
	return guiPath(`{window}Window.Root.Panel.Close`)
end
-- The tab buttons of a window, as paths (UIKit.Tabs names them "<Id>Tab").
local function tabsOf(window: string): { string }
	local list = {}
	local gui = me.PlayerGui:FindFirstChild(window .. "Window")
	local strip = gui and gui:FindFirstChild("Tabs", true)
	if strip then
		local buttons = {}
		for _, b in strip:GetChildren() do
			if b:IsA("GuiButton") and string.sub(b.Name, -3) == "Tab" then
				table.insert(buttons, b)
			end
		end
		table.sort(buttons, function(a, b)
			return a.LayoutOrder < b.LayoutOrder
		end)
		for _, b in buttons do
			table.insert(list, (string.gsub(b:GetFullName(), "^Players%.", "game.Players.")))
		end
	end
	return list
end

-- Every window that is open now, as close-button paths (the helper clicks them before a shot).
local function openWindows(): { string }
	local list = {}
	for _, gui in me.PlayerGui:GetChildren() do
		if gui:IsA("ScreenGui") and string.sub(gui.Name, -6) == "Window" and gui.Enabled then
			local panel = gui:FindFirstChild("Root") and gui.Root:FindFirstChild("Panel")
			local close = panel and panel:FindFirstChild("Close")
			if panel and panel.Visible and close then
				table.insert(list, guiPath(`{gui.Name}.Root.Panel.Close`))
			end
		end
	end
	return list
end

-- The spot in front of a building's pad, looking at it.
local function padShot(buildingId: string, zoom: number?, height: number?)
	local pad = BuildingConfig.Get(buildingId).Pad
	local center = plotPoint(pad.X, pad.Z, 0)
	local plotCenter = plotPoint(0, 0, 0)
	local out = Vector3.new(center.X - plotCenter.X, 0, center.Z - plotCenter.Z)
	out = if out.Magnitude > 0 then out.Unit else Vector3.zAxis
	local size = pad.Size * (zoom or 1.25)
	-- from the plot's middle side of the pad (stations face the ice), a little to the side
	local side = out:Cross(Vector3.yAxis)
	if height then
		-- a tall station (a Legendary dark tower, 40-80 studs) seen whole from beside its pad, a little inwards (backing
		-- towards the plot's middle would put the ice block in the way), on the side away from the gate
		local gate = plotPoint(0, 60, 0)
		local function at(sign: number): Vector3
			return center + side * sign * (height * 0.75 + size) - out * height * 0.5 + Vector3.new(0, height * 0.4 + 4, 0)
		end
		local from = if (at(1) - gate).Magnitude >= (at(-1) - gate).Magnitude then at(1) else at(-1)
		hold(from, center + Vector3.new(0, height * 0.47, 0), 62)
		return
	end
	local from = center - out * (size * 2.4 + 8) + side * size * 0.6 + Vector3.new(0, size * 1.3 + 6, 0)
	hold(from, center + Vector3.new(0, size * 0.75, 0), 55)
end

-- A building's Legendary height (BuildingConfig.TierHeights by its pad's group), for padShot.
local function legendaryHeight(buildingId: string): number
	for index, building in BuildingConfig.Buildings do
		if building.Id == buildingId then
			local heights = BuildingConfig.TierHeights[BuildingConfig.PadGroups[index]]
			return heights[#heights]
		end
	end
	return 40
end

local function rarityCreature(rarity: string): string
	for _, creature in CreatureConfig.Creatures do
		if creature.Rarity == rarity then
			return creature.Id
		end
	end
	return CreatureConfig.Creatures[1].Id
end

local function blockShot(close: boolean?)
	if close then
		hold(plotPoint(12, 30, 11), plotPoint(0, 0, 6), 50)
	else
		hold(plotPoint(14, 34, 14), plotPoint(0, 0, 6), 55)
	end
end

local function freshBlock(level: number, creatureId: string)
	dbg("SetBlockLevel", { Level = level })
	task.wait(0.5)
	dbg("PickCreature", { Creature = creatureId })
	waitFor(function()
		local plot = workspace.Plots:FindFirstChild("Plot" .. plotIndex())
		return plot ~= nil and plot.Block:GetAttribute("CreatureId") == creatureId and plot.Block:GetAttribute("Present") == true
	end, 8)
end

local function plazaThing(name: string): BasePart?
	local plaza = workspace:FindFirstChild("Plaza")
	local found = plaza and plaza:FindFirstChild(name, true)
	if found and found:IsA("Model") then
		return found.PrimaryPart or found:FindFirstChildWhichIsA("BasePart", true)
	end
	return found
end

-- A shot of a plaza object from the plaza's middle side.
local function plazaShot(name: string, distance: number, height: number, lift: number?)
	local part = plazaThing(name)
	if not part then
		warn("[VisualReview] no plaza part " .. name)
		return
	end
	local pos = part.Position
	local inward = Vector3.new(-pos.X, 0, -pos.Z)
	inward = if inward.Magnitude > 0 then inward.Unit else Vector3.zAxis
	standAt(pos + inward * (distance + 6) + Vector3.new(0, 4, 0), pos)
	hold(pos + inward * distance + Vector3.new(0, height, 0), pos + Vector3.new(0, lift or 3, 0), 55)
end

-- Only these buildings on the plot (every other one set to 0), so a shot shows one station on its own.
local function onlyBuildings(keep: { [string]: boolean })
	local owned = progress().Buildings or {}
	for _, building in BuildingConfig.Buildings do
		if not keep[building.Id] and (owned[building.Id] or 0) > 0 then
			dbg("SetBuilding", { Building = building.Id, Count = 0, Upgrades = 0 })
		end
	end
end

local LAYER_LEVELS = { 5, 15, 25, 35, 45, 55 }
local RARITIES = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic" }
local PHONES = { "desktop", "844x390", "667x375" }
local WINDOWS = { "Build", "Upgrades", "Pets", "Book", "Rebirth", "Shop", "Codes" }

-- The shots ---------------------------------------------------------------------------------------

local SHOTS = {}
local TIER_ZOOM = { 0.8, 0.95, 1.1, 1.3, 1.6 } -- (bigger tiers need the camera further back)
local function shot(name: string, run, sizes)
	table.insert(SHOTS, { Name = name, Run = run, Sizes = sizes or { "desktop" } })
end

-- Starting states per category.
local PREPARE = {
	["world-dressing"] = function()
		dbg("SetTutorialStep", { Step = 6 })
		dbg("SetBlockLevel", { Level = 400 }) -- (no rescues between the shots)
		dbg("PetsSample") -- (one pet follows you; five wander in your plot)
		-- three stations built, the other five pads empty (their outlines; your plot's ghosts)
		local keep = { IcePickPost = true, HeatLamp = true, ChiselMill = true }
		onlyBuildings(keep)
		for _, id in { "IcePickPost", "HeatLamp", "ChiselMill" } do
			dbg("SetBuilding", { Building = id, Count = 10, Upgrades = 0 })
		end
		workspace:SetAttribute("VisualReviewSeasonal", nil)
		home()
		task.wait(2)
	end,
	buildings = function()
		dbg("ResetSave")
		task.wait(3)
		dbg("SetTutorialStep", { Step = 6 }) -- (the tutorial's spotlight would lock the HUD)
		dbg("SetBlockLevel", { Level = 400 })
		home()
	end,
	tools = function()
		dbg("ResetSave") -- (no Golden page yet, so the tiers show their own look; the golden skin is last)
		task.wait(3)
		dbg("SetTutorialStep", { Step = 6 })
		dbg("SetBlockLevel", { Level = 400 }) -- (no rescue banners: the developer's Auto Pick taps in the plot)
		home()
	end,
	ice = function()
		dbg("SetRebirths", { Rebirths = 3 }) -- layer 6 open
		onlyBuildings({}) -- (no building hits: the low blocks would break before their shot)
		setReduced(false)
		home()
	end,
	pets = function()
		dbg("SetRebirths", { Rebirths = 10 }) -- every rank slot
		home()
	end,
	rescue = function()
		dbg("SetBuilding", { Building = "HeatLamp", Count = 25, Upgrades = 2 }) -- (some income, so the burst isn't +0)
		-- every creature seen once, so a rescue isn't "new" (a new one opens the Book); new_badge is the exception
		for _, creature in CreatureConfig.Creatures do
			petOf(creature.Id, false)
		end
		home()
	end,
	world = function()
		home()
	end,
	["day-night"] = function()
		setReduced(false)
		home()
	end,
	ui = function()
		-- a calm screen: no rescues (no buildings, high block level), no creature new (a new one opens the Book)
		onlyBuildings({})
		dbg("SetBlockLevel", { Level = 400 })
		for _, creature in CreatureConfig.Creatures do
			petOf(creature.Id, false)
		end
		home()
	end,
	["behind-windows"] = function()
		onlyBuildings({}) -- (a calm plot: no rescues)
		dbg("SetBlockLevel", { Level = 400 })
		me:SetAttribute("BehindWindowsHome", nil) -- (the first shot sends you home)
	end,
	book = function()
		dbg("ResetSave") -- (an empty book: every creature given is new)
		task.wait(3)
		onlyBuildings({})
		dbg("SetBlockLevel", { Level = 400 })
		home()
	end,
	effects = function()
		onlyBuildings({})
		dbg("SetBlockLevel", { Level = 400 })
		for _, creature in CreatureConfig.Creatures do
			petOf(creature.Id, false)
		end
		task.wait(3)
		home()
	end,
}

-- Buildings: every tier, Masterwork, each upgrade at 100 owned, the fence ring, the build moments.
for _, building in BuildingConfig.Buildings do
	local id = building.Id
	for tier, owned in BuildingConfig.StationMilestones do
		shot(`buildings/{id}_T{tier}`, function()
			onlyBuildings({ [id] = true })
			dbg("SetBuilding", { Building = id, Count = owned, Upgrades = 0 })
			padShot(id, TIER_ZOOM[tier], if tier == #BuildingConfig.StationMilestones then legendaryHeight(id) else nil)
			return { Wait = 3 }
		end)
	end
	for upgrades = 1, 4 do
		shot(`buildings/{id}_T5_U{upgrades}`, function()
			dbg("SetBuilding", { Building = id, Count = 100, Upgrades = upgrades })
			padShot(id, TIER_ZOOM[5], legendaryHeight(id))
			return { Wait = 3 }
		end)
	end
	shot(`buildings/{id}_Masterwork`, function()
		dbg("SetBuilding", { Building = id, Count = 100, Upgrades = 5 })
		padShot(id, TIER_ZOOM[5], legendaryHeight(id))
		return { Wait = 3 }
	end)
	shot(`buildings/{id}_Masterwork_close`, function()
		dbg("SetBuilding", { Building = id, Count = 100, Upgrades = 5 })
		padShot(id, 1.0)
		return { Wait = 3 }
	end)
end
shot("buildings/fence_ring", function()
	-- a faded Ice Pick Post becomes the fence once the next building up is owned (below its Legendary: a dark tower
	-- never fades)
	onlyBuildings({ IcePickPost = true, HeatLamp = true })
	dbg("SetBuilding", { Building = "IcePickPost", Count = 50, Upgrades = 5 })
	dbg("SetBuilding", { Building = "HeatLamp", Count = 10, Upgrades = 0 })
	hold(plotPoint(-46, 64, 46), plotPoint(0, 0, 2), 60)
	return { Wait = 3 }
end)
shot("buildings/overview_all_masterwork", function()
	for _, building in BuildingConfig.Buildings do
		dbg("SetBuilding", { Building = building.Id, Count = 100, Upgrades = 5 })
	end
	hold(plotPoint(-30, 75, 55), plotPoint(0, -5, 4), 60)
	return { Wait = 4 }
end)
shot("buildings/moment_rise", function()
	onlyBuildings({})
	dbg("AddCrystals", { Amount = 1e6 })
	padShot("HeatLamp")
	task.wait(1.5)
	ReplicatedStorage.BuyBuilding:InvokeServer("HeatLamp", 1)
	return { Wait = 0.5 }
end)
shot("buildings/moment_evolved", function()
	onlyBuildings({ ChiselMill = true })
	dbg("SetBuilding", { Building = "ChiselMill", Count = 9, Upgrades = 0 })
	dbg("AddCrystals", { Amount = 1e7 })
	padShot("ChiselMill")
	task.wait(1.5)
	ReplicatedStorage.BuyBuilding:InvokeServer("ChiselMill", 1)
	return { Wait = 0.35 }
end)

-- Tools: each of the 18 tools in the hand (close up, standing), then from the normal play camera mid-swing (frozen at
-- its family's strike) and walking; each family striking from the invisible ring round the ice; the magical tiers'
-- swings and hit effects (real clicks on the ice), with reduced effects too; the "New tool!" banner; the golden skin;
-- then each family's variants at the wind-up and the strike.
local function animator(): Animator?
	local humanoid = me.Character and me.Character:FindFirstChildOfClass("Humanoid")
	return humanoid and humanoid:FindFirstChildOfClass("Animator")
end
-- (the mid-swing shots pause the character's Animate script and hold its own swing animation still: Animate
-- would swap a frozen swing back to the plain hold after 0.3 s)
local function unfreeze()
	local anim = animator()
	for _, track in (if anim then anim:GetPlayingAnimationTracks() else {}) do
		if track.Speed == 0 then
			track:Stop(0) -- (an earlier shot's held swing: each shot runs this file afresh)
		end
	end
	local animate = me.Character and me.Character:FindFirstChild("Animate")
	if animate and animate:IsA("LocalScript") then
		animate.Enabled = true
	end
end
local function heldFamily()
	local tool = me.Character and me.Character:FindFirstChild("IceTool")
	local swing = SwingConfig.Swing(tool and tool:GetAttribute("Family"), tool and tool:GetAttribute("Tier"))
	if (SwingConfig.AnimationIds.R15[swing.Variants[1]] or 0) == 0 then
		return SwingConfig.Family(tool and tool:GetAttribute("Family")) -- (a heavy swing not uploaded yet)
	end
	return swing
end
local function holdSwing(at: number?, variant: string?)
	local animate = me.Character and me.Character:FindFirstChild("Animate")
	local anim = animator()
	if not (animate and anim) then
		return
	end
	local family = heldFamily()
	animate.Enabled = false
	local swingName = variant or family.Variants[1]
	for _, name in { swingName, SwingConfig.StanceOf(swingName) } do
		if (SwingConfig.AnimationIds.R15[name] or 0) == 0 then
			continue -- (not uploaded yet)
		end
		local animation = Instance.new("Animation")
		animation.AnimationId = "rbxassetid://" .. SwingConfig.AnimationIds.R15[name]
		local track = anim:LoadAnimation(animation)
		track.Priority = Enum.AnimationPriority.Action
		track:Play(0)
		RunService.RenderStepped:Wait()
		track.TimePosition = at or family.ImpactAt
		track:AdjustSpeed(0)
	end
end
local function playCamera()
	follow(Vector3.new(4, 4.5, 10.5), Vector3.new(0.5, 2.2, -2), 70)
end
local function swingShot()
	unfreeze()
	standAt(plotPoint(0, 26, 4), plotPoint(0, 0, 4))
	-- the play camera turned to the character's right side (as a player turns it), so the swing's arc shows
	follow(Vector3.new(9, 4, 4), Vector3.new(0, 2, -2.5), 70)
	task.wait(0.8)
	holdSwing() -- (the strike, in front of the character)
	return { Wait = 0.6 }
end
local function walkShot()
	unfreeze()
	standAt(plotPoint(-28, 30, 4), plotPoint(28, 30, 4))
	release()
	playCamera()
	local humanoid = me.Character and me.Character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid:MoveTo(plotPoint(30, 30, 4))
	end
	return { Wait = 1.1 }
end
local TOOL_LOOKS = {} -- the tiers with a model (all 18; a tier without one would hold its family's nearest)
for _, info in UpgradeConfig.Tools do
	if info.ModelId then
		table.insert(TOOL_LOOKS, info.Tier)
	end
end
for _, tier in TOOL_LOOKS do
	shot(`tools/tool_tier{tier}`, function()
		unfreeze()
		dbg("SetToolTier", { Tier = tier })
		task.wait(1)
		standAt(plotPoint(0, 26, 4), plotPoint(0, 0, 4))
		follow(Vector3.new(4.6, 3.0, -6.8), Vector3.new(0.9, 2.4, -0.2), 42)
		return { Wait = 1.5 }
	end)
	shot(`tools/tool_tier{tier}_swing`, function()
		dbg("SetToolTier", { Tier = tier })
		task.wait(1)
		return swingShot()
	end)
	shot(`tools/tool_tier{tier}_walk`, function()
		dbg("SetToolTier", { Tier = tier })
		task.wait(1)
		return walkShot()
	end)
end
-- Each family striking the ice from the ring (MapConfig.BlockRing): pressed against it, the strike lands on the face.
for _, familyName in SwingConfig.FamilyOrder do
	local tier = nil
	for _, candidate in TOOL_LOOKS do
		if UpgradeConfig.Tools[candidate].Family == familyName and candidate >= 4 then
			tier = candidate
			break
		end
	end
	shot(`tools/strike_at_ring_{string.lower(familyName)}`, function()
		unfreeze()
		dbg("SetToolTier", { Tier = tier })
		task.wait(1)
		-- up on the mound (a jump from the ground), walk at the ice until the ring stops you, then hold the strike
		standAt(plotPoint(0, 14.5, 8), plotPoint(0, 0, 8))
		release()
		local humanoid = me.Character and me.Character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid:MoveTo(plotPoint(0, 2, 4))
		end
		task.wait(2.5)
		hold(plotPoint(15, 10.5, 9), plotPoint(0, 10.5, 6), 50) -- (from the side: the gap between you and the ice)
		holdSwing()
		return { Wait = 0.6 }
	end)
end
-- The magical tiers: real clicks on the ice from the tap spot, seen from the side: the swing's trail in the tier's
-- colour and its hit effect bursting off the block.
local function magicShot(tier: number, reduced: boolean)
	unfreeze()
	setReduced(reduced)
	dbg("SetToolTier", { Tier = tier })
	freshBlock(400, "SnowBunny")
	home()
	hold(plotPoint(14, 30, 9), plotPoint(-1, 12, 5), 44)
	task.wait(3.5) -- (a layer banner from the level change passes first)
	local block = MapConfig.BlockBase(plotIndex())
	local point = camera:WorldToScreenPoint(block.Position + Vector3.new(0, 6, 0))
	local taps = {}
	for _ = 1, 14 do
		table.insert(taps, { math.floor(point.X + math.random(-10, 10)), math.floor(point.Y + math.random(-10, 10)) })
	end
	return { TapAt = taps, Wait = 0.9 }
end
for tier = 11, 18 do
	shot(`tools/magic_tier{tier}`, function()
		return magicShot(tier, false)
	end)
end
shot("tools/magic_tier18_reduced_effects", function()
	return magicShot(18, true)
end)
-- Buying a tool: "New tool!" with the tool turning in the banner, and the flash on it in the hand.
shot("tools/new_tool_banner", function()
	unfreeze()
	setReduced(false)
	staging.banners = true
	dbg("SetToolTier", { Tier = 12 })
	task.wait(1.5)
	home()
	playCamera()
	dbg("SetToolTier", { Tier = 13 })
	return { Wait = 0.9 }
end)
local TOP_LOOK = TOOL_LOOKS[#TOOL_LOOKS] or 1
-- Every tool from a phone's play camera (844x390, the HUD on), frozen at its family's strike: the tool must not fill
-- the view or hide the block.
for _, tier in TOOL_LOOKS do
	shot(`tools/phone_tier{tier}`, function()
		unfreeze()
		dbg("SetToolTier", { Tier = tier })
		task.wait(1)
		standAt(plotPoint(0, 26, 4), plotPoint(0, 0, 4))
		staging.hud = true
		follow(Vector3.new(1.5, 5.5, 11), Vector3.new(0, 3, -14), 70)
		task.wait(0.6)
		holdSwing()
		return { Wait = 0.8 }
	end, { "844x390" })
end
-- The held auras (IceLooks.ToolAuras, ToolAura: tiers 6-18), by day and at night: held (a little further out than the
-- close-up, so the particles show), walking at night, on the phone at night mid-swing, the flare on real hits, reduced
-- effects.
local function toolLook(look: string)
	dbg("SetDayLook", { Look = look })
	waitFor(function()
		return game:GetService("Lighting"):GetAttribute("LightingPreset") == look
	end, 8)
	task.wait(1.4)
end
local function auraHeld()
	standAt(plotPoint(0, 26, 4), plotPoint(0, 0, 4))
	follow(Vector3.new(5.5, 3.4, -8.5), Vector3.new(0.9, 3, -0.5), 46)
	return { Wait = 1.6 }
end
for tier = 6, 18 do
	for _, look in { "Day", "Night" } do
		shot(`tools/aura_tier{tier}_{string.lower(look)}`, function()
			unfreeze()
			setReduced(false)
			toolLook(look)
			dbg("SetToolTier", { Tier = tier })
			task.wait(1.2)
			return auraHeld()
		end)
	end
	shot(`tools/aura_tier{tier}_walk_night`, function()
		toolLook("Night")
		dbg("SetToolTier", { Tier = tier })
		task.wait(1)
		return walkShot()
	end)
	shot(`tools/phone_aura_tier{tier}_night`, function()
		unfreeze()
		toolLook("Night")
		dbg("SetToolTier", { Tier = tier })
		task.wait(1)
		standAt(plotPoint(0, 26, 4), plotPoint(0, 0, 4))
		staging.hud = true
		follow(Vector3.new(1.5, 5.5, 11), Vector3.new(0, 3, -14), 70)
		task.wait(0.6)
		holdSwing()
		return { Wait = 0.8 }
	end, { "844x390" })
end
-- Frame strips (TOOL_AURAS.png): each tier walking past a three-quarter camera, three frames at night then two by day,
-- so the particles and the trail show (a single still catches little of them).
local STRIP_FRAMES = { { "Night", true }, { "Night", false }, { "Night", false }, { "Day", true }, { "Day", false } }
for tier = 6, 18 do
	for index, frameSpec in STRIP_FRAMES do
		shot(`tools/aura_strip_t{tier}_{index}`, function()
			local look, start = frameSpec[1], frameSpec[2]
			if start then
				unfreeze()
				setReduced(false)
				toolLook(look)
				dbg("SetToolTier", { Tier = tier })
				task.wait(1)
				standAt(plotPoint(-26, 30, 4), plotPoint(26, 30, 4))
				release()
				local humanoid = me.Character and me.Character:FindFirstChildOfClass("Humanoid")
				if humanoid then
					humanoid:MoveTo(plotPoint(40, 30, 4))
				end
				follow(Vector3.new(9, 4.5, -10), Vector3.new(0.5, 2.8, 0), 50)
				return { Wait = 0.9 }
			end
			follow(Vector3.new(9, 4.5, -10), Vector3.new(0.5, 2.8, 0), 50)
			return { Wait = 0.12 }
		end)
	end
end
for _, tier in { 7, 10, 12, 14, 16, 18 } do
	shot(`tools/aura_flare_tier{tier}`, function()
		toolLook("Night")
		local setup = magicShot(tier, false)
		setup.Wait = 0.12 -- (the flare: just after the last hit)
		return setup
	end)
end
shot("tools/aura_tier18_reduced_night", function()
	unfreeze()
	toolLook("Night")
	setReduced(true)
	dbg("SetToolTier", { Tier = 18 })
	task.wait(1.2)
	local setup = auraHeld()
	return setup
end)
shot("tools/aura_tier18_reduced_off_again", function()
	setReduced(false)
	return auraHeld()
end)
-- The Book's Holiday tab (both holiday creatures rescued): the candy-cane skin, before the golden one (which wins).
shot("tools/tool_candy_cane_skin", function()
	unfreeze()
	for _, creatureId in { "GingerbreadPenguin", "JingleReindeer" } do
		petOf(creatureId, false)
	end
	dbg("SetToolTier", { Tier = TOP_LOOK })
	task.wait(1.5)
	standAt(plotPoint(0, 26, 4), plotPoint(0, 0, 4))
	follow(Vector3.new(4.6, 3.0, -6.8), Vector3.new(0.9, 2.4, -0.2), 42)
	return { Wait = 1.5 }
end)
shot("tools/tool_candy_cane_skin_swing", swingShot)
shot("tools/tool_candy_cane_skin_tier12", function()
	unfreeze()
	dbg("SetToolTier", { Tier = 12 })
	task.wait(1.5)
	standAt(plotPoint(0, 26, 4), plotPoint(0, 0, 4))
	follow(Vector3.new(4.6, 3.0, -6.8), Vector3.new(0.9, 2.4, -0.2), 42)
	return { Wait = 1.5 }
end)
shot("tools/aura_candy_cane_tier17_night", function()
	unfreeze()
	for _, creatureId in { "GingerbreadPenguin", "JingleReindeer" } do
		petOf(creatureId, false)
	end
	toolLook("Night")
	dbg("SetToolTier", { Tier = 17 })
	task.wait(1.5)
	return auraHeld()
end)
shot("tools/tool_golden_skin", function()
	-- the Creature Book's Golden page: every creature Golden
	for _, creature in CreatureConfig.Creatures do
		petOf(creature.Id, true)
	end
	dbg("SetToolTier", { Tier = TOP_LOOK })
	dbg("Respawn")
	task.wait(4)
	standAt(plotPoint(0, 26, 4), plotPoint(0, 0, 4))
	follow(Vector3.new(4.6, 3.0, -6.8), Vector3.new(0.9, 2.4, -0.2), 42)
	return { Wait = 1.5 }
end)
shot("tools/tool_golden_skin_swing", swingShot)
shot("tools/aura_golden_tier17_night", function()
	unfreeze()
	toolLook("Night")
	dbg("SetToolTier", { Tier = 17 })
	task.wait(1.5)
	return auraHeld()
end)
-- Each family's variants (SwingConfig), held at the top of the wind-up and at the strike, from the play camera's side.
for _, familyName in SwingConfig.FamilyOrder do
	local family = SwingConfig.Families[familyName]
	local tier = nil
	for _, candidate in TOOL_LOOKS do
		if UpgradeConfig.Tools[candidate].Family == familyName then
			tier = candidate
			break
		end
	end
	for _, variant in (if tier then family.Variants else {}) do
		for _, moment in { { "windup", family.WindUpEnd }, { "strike", family.ImpactAt } } do
			shot(`tools/swing_{string.lower(familyName)}_{string.lower(variant)}_{moment[1]}`, function()
				unfreeze()
				dbg("SetToolTier", { Tier = tier })
				standAt(plotPoint(0, 26, 4), plotPoint(0, 0, 4))
				follow(Vector3.new(8, 4, 5), Vector3.new(0, 2, -2.5), 70)
				task.wait(0.8)
				holdSwing(moment[2], variant)
				return { Wait = 0.6 }
			end)
		end
	end
end -- (after the golden skin shot: the skin is already on)
-- The heavy swings (tiers 14-18) next to their family's normal swing, the same tool, frame by frame: each held at six
-- moments through the swing (STRIP: shares of its length), from the play camera's side (HEAVY_SWINGS.png).
local STRIP = { 0.12, 0.25, 0.38, 0.5, 0.65, 0.85 }
local function holdAt(variant: string, dip: string, at: number)
	local animate = me.Character and me.Character:FindFirstChild("Animate")
	local anim = animator()
	if not (animate and anim) then
		return
	end
	animate.Enabled = false
	for _, name in { variant, dip } do
		local id = SwingConfig.AnimationIds.R15[name] or 0
		if id > 0 then
			local animation = Instance.new("Animation")
			animation.AnimationId = "rbxassetid://" .. id
			local track = anim:LoadAnimation(animation)
			track.Priority = Enum.AnimationPriority.Action
			track:Play(0)
			RunService.RenderStepped:Wait()
			track.TimePosition = at
			track:AdjustSpeed(0)
		end
	end
end
for tier = SwingConfig.Weights.Heavy.FromTier, 18 do
	local familyName = UpgradeConfig.Tools[tier].Family
	local family = SwingConfig.Family(familyName)
	for _, weight in { "normal", "heavy" } do
		local swing = if weight == "heavy" then family.Heavy else family
		for index, share in STRIP do
			shot(`tools/heavy_strip_t{tier}_{weight}_{index}`, function()
				unfreeze()
				dbg("SetToolTier", { Tier = tier })
				task.wait(0.6)
				standAt(plotPoint(0, 26, 4), plotPoint(0, 0, 4))
				follow(Vector3.new(9, 4, 4), Vector3.new(0, 2.5, -2.5), 70)
				task.wait(0.5)
				holdAt(swing.Variants[1], SwingConfig.StanceOf(swing.Variants[1]), share * swing.Length)
				return { Wait = 0.5 }
			end)
		end
	end
end
shot("tools/tool_golden_skin_walk", walkShot)

-- Choosing the tool you hold (the Tools tab's Equip, EquipTool): tools up to the Lava Axe owned, the Iron Pick held.
local function equipSetup(held: number)
	unfreeze()
	setReduced(false)
	dbg("SetToolTier", { Tier = 14 })
	task.wait(0.8)
	dbg("SetEquippedTool", { Tier = held })
	task.wait(1.2)
end
shot("tools/equip/tools_tab", function()
	equipSetup(4)
	staging.hud = true
	uiCamera()
	return { Clicks = { menu("Upgrades"), guiPath("UpgradesWindow.Root.Panel.Box.Content.Tabs.ToolsTab") }, Close = { closeOf("Upgrades") }, Wait = 1.5 }
end, PHONES)
shot("tools/equip/held_iron_pick", function()
	equipSetup(4)
	standAt(plotPoint(0, 26, 4), plotPoint(0, 0, 4))
	follow(Vector3.new(4.6, 3.0, -6.8), Vector3.new(0.9, 2.4, -0.2), 42)
	return { Wait = 1.2 }
end)
shot("tools/equip/held_iron_pick_swing", function()
	equipSetup(4)
	return swingShot()
end)
shot("tools/equip/held_iron_pick_tap", function()
	equipSetup(4)
	freshBlock(400, "SnowBunny")
	home()
	staging.hud = true
	hold(plotPoint(10, 34, 10), plotPoint(0, 8, 5), 50)
	task.wait(1.5)
	local block = MapConfig.BlockBase(plotIndex())
	local point = camera:WorldToScreenPoint(block.Position + Vector3.new(0, 4, 0))
	return { TapAt = { { math.floor(point.X), math.floor(point.Y) } }, Wait = 0.25 }
end)
shot("tools/equip/held_lava_axe_tap", function()
	equipSetup(14)
	freshBlock(400, "SnowBunny")
	home()
	staging.hud = true
	hold(plotPoint(10, 34, 10), plotPoint(0, 8, 5), 50)
	task.wait(1.5)
	local block = MapConfig.BlockBase(plotIndex())
	local point = camera:WorldToScreenPoint(block.Position + Vector3.new(0, 4, 0))
	return { TapAt = { { math.floor(point.X), math.floor(point.Y) } }, Wait = 0.25 }
end)

-- Ice: every layer with every rarity, the crack stages, the shatter, the sled, the Mythic Block.
for layer, level in LAYER_LEVELS do
	for _, rarity in RARITIES do
		shot(`ice/layer{layer}_{rarity}`, function()
			freshBlock(level, rarityCreature(rarity))
			blockShot(true)
			return { Wait = 2 }
		end)
	end
end
for stage, percent in { 100, 79, 59, 39, 19 } do
	shot(`ice/crack_stage{stage - 1}`, function()
		freshBlock(15, "GlacierOtter")
		dbg("SetBlockHp", { Percent = percent })
		blockShot(true)
		return { Wait = 1.5 }
	end)
end
shot("ice/shatter", function()
	freshBlock(15, "GlacierOtter")
	blockShot(false)
	task.wait(1)
	dbg("ForceRescue")
	waitFor(function() -- (the block's own pieces, flung apart)
		return workspace:FindFirstChild("ClientEffects") ~= nil and workspace.ClientEffects:FindFirstChild("IcePiece01") ~= nil
	end, 3)
	task.wait(0.15)
	return { Wait = 0 }
end)
shot("ice/sled_arrival", function()
	freshBlock(15, "GlacierOtter")
	blockShot(false)
	task.wait(1)
	dbg("ForceRescue")
	-- the next block slides in on its sled when it becomes present (IceLooks.SledSeconds)
	local block = workspace.Plots:FindFirstChild("Plot" .. plotIndex()).Block
	waitFor(function()
		return block:GetAttribute("Present") == false
	end, 3)
	waitFor(function()
		return block:GetAttribute("Present") == true
	end, 10)
	task.wait(0.3)
	return { Wait = 0 }
end)
shot("ice/mythic_block", function()
	freshBlock(15, "SnowBunny")
	dbg("SimulateReceipt", { Product = "MythicBlock", GiftTo = 0 })
	task.wait(0.5)
	dbg("ForceRescue")
	hold(plotPoint(11, 40, 15), plotPoint(0, 0, 12), 55)
	return { Wait = 5.5 }
end)

-- The rarity auras up close (Epic, Legendary, Mythic) on the bright, the deep and the dark layers.
for _, rarity in { "Epic", "Legendary", "Mythic" } do
	for _, layer in { 1, 3, 6 } do
		shot(`ice/aura_{rarity}_layer{layer}`, function()
			freshBlock(LAYER_LEVELS[layer], rarityCreature(rarity))
			hold(plotPoint(11, 40, 15), plotPoint(0, 0, 12), 55)
			return { Wait = 2.5 }
		end)
	end
end
shot("ice/aura_Legendary_reduced", function() -- (reduced effects: the ring and fewer particles, no rays or flames)
	setReduced(true)
	freshBlock(LAYER_LEVELS[2], rarityCreature("Legendary"))
	hold(plotPoint(11, 40, 15), plotPoint(0, 0, 12), 55)
	task.wait(1)
	return { Wait = 2 }
end)
-- Each layer from the tapping spot (the play camera), with an Epic creature.
for layer, level in LAYER_LEVELS do
	shot(`ice/tapping_layer{layer}`, function()
		setReduced(false)
		freshBlock(level, rarityCreature("Epic"))
		home()
		follow(Vector3.new(4, 7, 12), Vector3.new(0, 3, -16), 60)
		return { Wait = 2.5 }
	end)
end
-- The block at the tapping spot with the HUD, at phone sizes.
shot("ice/tapping_phone", function()
	freshBlock(LAYER_LEVELS[2], rarityCreature("Legendary"))
	home()
	staging.hud = true
	follow(Vector3.new(4, 7, 12), Vector3.new(0, 3, -16), 60)
	return { Wait = 2.5 }
end, PHONES)
-- A tap: the squash and the white glint where the pick strikes (real clicks on the block).
shot("ice/tap_glint", function()
	freshBlock(LAYER_LEVELS[2], rarityCreature("Rare"))
	hold(plotPoint(8, 27, 11), plotPoint(0, 0, 12), 50)
	task.wait(0.6)
	local view = workspace.ClientIce:FindFirstChild("IceView" .. plotIndex())
	local block = view and view:FindFirstChild("IceBlock")
	local taps = {}
	if block then
		for i = 1, 6 do
			local point = camera:WorldToScreenPoint(block.Position + Vector3.new((i % 3 - 1) * 1.5, (i % 2) * 2, 0))
			table.insert(taps, { math.floor(point.X), math.floor(point.Y) })
		end
	end
	return { TapAt = taps, Wait = 0.45 }
end)
-- A crack stage: chunks break off the top and fall.
shot("ice/crack_chunks", function()
	freshBlock(LAYER_LEVELS[3], rarityCreature("Rare"))
	hold(plotPoint(9, 32, 13), plotPoint(0, 0, 11), 55)
	task.wait(1)
	dbg("SetBlockHp", { Percent = 59 })
	return { Wait = 0.35 }
end)
-- From the plaza: every free plot holds the same rare block (the auras must read across the plaza).
for _, case in { { "legendary_layer2", "Legendary", 2 }, { "mythic_layer5", "Mythic", 5 }, { "legendary_layer1", "Legendary", 1 } } do
	shot(`ice/plaza_{case[1]}`, function()
		dbg("ClearDummyPlots")
		freshBlock(LAYER_LEVELS[case[3]], rarityCreature(case[2]))
		dbg("FillDummyPlots", { Creature = rarityCreature(case[2]), Level = LAYER_LEVELS[case[3]], Layer = case[3], Stage = 0 })
		local angle = (plotIndex() - 1) / MapConfig.PlotCount * math.pi * 2
		local out = Vector3.new(math.sin(angle), 0, math.cos(angle))
		standAt(-out * 20 + Vector3.new(0, 4, 0), Vector3.zero)
		hold(-out * 36 + Vector3.new(0, 34, 0), out * MapConfig.RingRadius + Vector3.new(0, 7, 0), 64)
		return { Wait = 4 }
	end)
end

-- Pets: each creature following, Golden too, the slot layouts, the aurora trail.
for _, creature in CreatureConfig.Creatures do
	for _, golden in { false, true } do
		shot(`pets/{creature.Id}{if golden then "_golden" else ""}`, function()
			local pet = petOf(creature.Id, golden)
			if pet then
				equipOnly({ pet.Uid })
			end
			standAt(plotPoint(0, 30, 4), plotPoint(0, 60, 4))
			-- a close-up of the pet itself (its model is Workspace.ClientEffects.Pet_<player>_<creature>)
			local model
			waitFor(function()
				local folder = workspace:FindFirstChild("ClientEffects")
				model = folder and folder:FindFirstChild(`Pet_{me.Name}_{creature.Id}`)
				return model ~= nil
			end, 6)
			task.wait(2)
			local r = root()
			if model and r then
				local at = model:GetPivot().Position
				local size = model:GetExtentsSize().Magnitude
				-- pets face the way the player faces: film the face from the front, on the pet's own side, so
				-- the character isn't in between
				local right = r.CFrame.RightVector
				local side = if (at - r.Position):Dot(right) < 0 then -right else right
				local dir = (side + r.CFrame.LookVector * 0.55).Unit
				hold(at + dir * (size * 1.7 + 2) + Vector3.new(0, size * 0.45, 0), at + Vector3.new(0, size * 0.1, 0), 40)
			else
				follow(Vector3.new(-7, 4, -9), Vector3.new(0, 1, 4), 45)
			end
			return { Wait = 1.5 }
		end)
	end
end
-- The four creatures added on 2026-11-29: each following beside the avatar, and each frozen in its first layer's ice.
local NEW_PETS = { NarwhalCalf = 15, SnowLeopardCub = 25, MammothCalf = 25, FrostGriffin = 35 } -- (a level in its first layer)
for id, level in NEW_PETS do
	shot(`pets/with_avatar_{id}`, function()
		local pet = petOf(id, false)
		if pet then
			equipOnly({ pet.Uid })
		end
		standAt(plotPoint(0, 30, 4), plotPoint(0, 60, 4))
		follow(Vector3.new(0, 6, 16), Vector3.new(0, 1.5, -2), 45)
		task.wait(1.5)
		follow(Vector3.new(5, 6.5, 17), Vector3.new(-0.5, 0.5, 2), 38)
		return { Wait = 2 }
	end)
	shot(`ice/frozen_{id}`, function()
		freshBlock(level, id)
		blockShot(true)
		return { Wait = 1.5 }
	end)
end
for count = 1, 7 do
	shot(`pets/slots_{count}`, function()
		local uids = {}
		for index = 1, count do
			local creature = CreatureConfig.Creatures[index * 2]
			local pet = petOf(creature.Id, false)
			if pet then
				table.insert(uids, pet.Uid)
			end
		end
		equipOnly(uids)
		standAt(plotPoint(0, 30, 4), plotPoint(0, 60, 4))
		follow(Vector3.new(-9, 10, -12), Vector3.new(0, 0, 5), 50)
		return { Wait = 3 }
	end)
end
-- The giants: the four Legendary and Mythic pets following together with two small ones (sizes by rarity, spacing).
shot("pets/giants", function()
	local uids = {}
	for _, id in { "SnowBunny", "MiniYeti", "AuroraFox", "SpiritWhale", "FrostDragonHatchling", "SnowPhoenix" } do
		local pet = petOf(id, false)
		if pet then
			table.insert(uids, pet.Uid)
		end
	end
	equipOnly(uids)
	standAt(Vector3.new(0, 6, 40), Vector3.new(0, 6, 80)) -- (the open plaza, facing away from its sign)
	task.wait(4)
	follow(Vector3.new(-24, 20, -26), Vector3.new(0, 2, 9), 50)
	return { Wait = 2 }
end)
-- The giants from the front (their faces), beside the avatar and a Common pet, then a close-up of each giant's face.
local GIANTS = { "FrostDragonHatchling", "SnowPhoenix", "AuroraFox", "SpiritWhale" }
local function equipGiants()
	local uids = {}
	for _, id in { "SnowBunny", "FrostDragonHatchling", "SnowPhoenix", "AuroraFox", "SpiritWhale" } do
		local pet = petOf(id, false)
		if pet then
			table.insert(uids, pet.Uid)
		end
	end
	equipOnly(uids)
end
shot("pets/giants_front", function()
	equipGiants()
	standAt(Vector3.new(0, 6, 40), Vector3.new(0, 6, 80)) -- (the open plaza, facing away from its sign)
	task.wait(4)
	follow(Vector3.new(-10, 7, -30), Vector3.new(0, 4, 4), 50)
	return { Wait = 3 }
end)
for _, id in GIANTS do
	shot(`pets/face_{id}`, function()
		-- the giant on its own, standing still in the open plaza (a follower would turn away with the camera)
		equipOnly({})
		standAt(Vector3.new(0, 6, 40), Vector3.new(0, 6, 80))
		local fx = workspace:FindFirstChild("ClientEffects")
		local old = fx and fx:FindFirstChild("FaceShotPet")
		if old then
			old:Destroy()
		end
		local spot = CFrame.lookAt(Vector3.new(14, 2.2, 62), Vector3.new(0, 2.2, 40))
		local model = PetLooks.Build(id, spot, "Normal")
		if not model then
			return { Wait = 1 }
		end
		model.Name = "FaceShotPet"
		model.Parent = fx or workspace
		local size = model:GetExtentsSize().Y
		if model:GetAttribute("Flying") then
			model:PivotTo(spot * CFrame.new(0, size * 0.22 + 1, 0))
		end
		task.wait(2)
		local head = model:FindFirstChild("B_head")
		local at = (if head then head.Position else model:GetPivot().Position + Vector3.new(0, size * 0.75, 0)) + Vector3.new(0, size * 0.02, 0)
		local pivot = model:GetPivot()
		hold(at + pivot.LookVector * size * 1.05 + Vector3.new(0, size * 0.1, 0) + pivot.RightVector * size * 0.35, at, 26)
		task.delay(8, function()
			model:Destroy()
		end)
		return { Wait = 1.5 }
	end)
end
shot("pets/aurora_trail", function()
	for _, creature in CreatureConfig.Creatures do
		if creature.Rarity == "Mythic" then
			petOf(creature.Id, false)
		end
	end
	dbg("Respawn")
	task.wait(4)
	release()
	local r = root()
	local hum = me.Character and me.Character:FindFirstChildOfClass("Humanoid")
	if r and hum then
		hum:MoveTo(r.Position + r.CFrame.LookVector * 40)
	end
	follow(Vector3.new(-8, 5, 6), Vector3.new(0, 1, 3), 50)
	return { Wait = 1.2 }
end)

-- Rescue moments: each rarity's banner and confetti, the NEW badge, the server announcement.
for _, rarity in RARITIES do
	shot(`rescue/{rarity}`, function()
		freshBlock(15, rarityCreature(rarity))
		blockShot(false)
		task.wait(1)
		dbg("ForceRescue")
		return { Wait = 0.7 }
	end)
end
shot("rescue/server_announcement", function()
	freshBlock(45, "SpiritWhale")
	blockShot(false)
	return { Wait = 0.8 }
end)
shot("rescue/new_badge", function()
	dbg("ResetSave")
	task.wait(3)
	dbg("SetTutorialStep", { Step = 6 })
	home()
	freshBlock(3, "SnowBunny")
	blockShot(false)
	task.wait(1)
	dbg("ForceRescue")
	return { Wait = 1.6, Close = { closeOf("Book") }, After = 3 } -- (a new creature opens the Book a moment later)
end)

-- World: the plot parts, the plaza, the Ice Comet, the terrain and the overall views.
shot("world/plot_gate_and_name_boards", function()
	staging.hud = false
	hold(plotPoint(10, 92, 16), plotPoint(0, 50, 9), 55)
	return { Wait = 2 }
end)
shot("world/plot_walls_and_stage", function()
	staging.hud = false
	hold(plotPoint(-72, 78, 40), plotPoint(-10, 0, 2), 60)
	return { Wait = 2 }
end)
shot("world/plot_ice_stage", function()
	staging.hud = false
	hold(plotPoint(20, 30, 8), plotPoint(0, 0, 2), 55)
	return { Wait = 2 }
end)
for _, rebirths in { 1, 2, 3, 6, 10 } do
	shot(`world/rank_trim_{rebirths}_rebirths`, function()
		staging.hud = false
		dbg("SetRebirths", { Rebirths = rebirths })
		dbg("Respawn")
		task.wait(4)
		hold(plotPoint(16, 80, 14), plotPoint(0, 50, 7), 50)
		return { Wait = 2 }
	end)
end
shot("world/plaza_leaderboards", function()
	-- (from beside the middle, not through it: the Christmas tree stands there while the event is on)
	standAt(Vector3.new(18, 6, -14), Vector3.new(-20, 6, -45))
	hold(Vector3.new(25, 22, -10), Vector3.new(-20, 8, -45), 70)
	return { Wait = 3 }
end)
for _, board in { "BoardCrystals", "BoardRebirths", "BoardRescued" } do
	shot(`world/plaza_{string.lower(board)}`, function()
		plazaShot(board, 30, 6, 12)
		return { Wait = 3 }
	end)
end
shot("world/plaza_daily_chest", function()
	staging.hud = false
	plazaShot("DailyChest", 18, 7, 3)
	return { Wait = 3 }
end)
shot("world/plaza_codes_kiosk", function()
	staging.hud = false
	plazaShot("CodesBoard", 22, 8, 6)
	return { Wait = 3 }
end)
shot("world/plaza_snow_garden", function() -- (where the VIP lounge stood until 2026-11-29)
	staging.hud = false
	plazaShot("Drift1", 30, 14, 3)
	return { Wait = 3 }
end)
shot("world/home_beacon", function()
	staging.hud = false
	standAt(Vector3.new(0, 6, 0), plotPoint(0, 0, 0))
	local target = plotPoint(0, 0, 40)
	hold(Vector3.new(0, 18, 0) - (target - Vector3.new(0, 18, 0)).Unit * 20, target, 55)
	return { Wait = 3 }
end)
-- The Ice Comet (CometView): its landing (the flash and the shockwave), and it cracking apart and fading. The comet
-- in its crater at day, dusk and night is in day-night/ice_comet_<look>.
local function cometSpot(): Vector3
	local state = workspace:FindFirstChild("IceComet")
	return state and state:GetAttribute("Spot") or Vector3.new(0, 0, -34)
end
local function ensureComet(fresh: boolean?)
	local state = workspace:WaitForChild("IceComet")
	if fresh and state:GetAttribute("State") == "Landed" then
		dbg("EndComet")
		waitFor(function()
			return state:GetAttribute("State") == "Idle"
		end, 5)
		task.wait(3.5) -- (its fade)
	end
	if state:GetAttribute("State") ~= "Landed" then
		dbg("SpawnComet")
	end
	waitFor(function()
		return state:GetAttribute("State") == "Landed"
	end, 5)
end
shot("world/ice_comet_landing", function()
	staging.hud = false
	local spot = cometSpot()
	standAt(spot + Vector3.new(6, 4, 44), spot)
	hold(spot + Vector3.new(18, 16, 46), spot + Vector3.new(0, 3, 0), 60)
	ensureComet(true)
	return { Wait = 0.1 }
end)
shot("world/ice_comet_standing", function()
	staging.hud = false
	ensureComet()
	local spot = cometSpot()
	standAt(spot + Vector3.new(5, 4, 22), spot)
	hold(spot + Vector3.new(13, 10, 27), spot + Vector3.new(0, 3, 0), 55)
	return { Wait = 2 }
end)
shot("world/ice_comet_fading", function()
	staging.hud = false
	ensureComet()
	local spot = cometSpot()
	standAt(spot + Vector3.new(5, 4, 22), spot)
	hold(spot + Vector3.new(13, 10, 27), spot + Vector3.new(0, 3, 0), 55)
	task.wait(1)
	dbg("EndComet")
	return { Wait = 1.3 }
end)
shot("world/terrain_pines_sky", function()
	staging.hud = false
	hold(Vector3.new(120, 80, 260), Vector3.new(0, 20, 0), 70)
	return { Wait = 4 }
end)
shot("world/overview_plaza", function()
	staging.hud = false
	standAt(Vector3.new(0, 6, 30), Vector3.zero)
	hold(Vector3.new(0, 55, 95), Vector3.new(0, 4, 0), 65)
	return { Wait = 4 }
end)
shot("world/overview_ring", function()
	staging.hud = false
	hold(Vector3.new(0, 260, 330), Vector3.new(0, 0, 0), 60)
	return { Wait = 5 }
end)
shot("world/overview_tapping_spot", function()
	home()
	follow(Vector3.new(4, 7, 12), Vector3.new(0, 3, -16), 60)
	return { Wait = 3 }
end)

-- Day-night: the same views in each look of the cycle (LightingConfig.Cycle.Order, forced with the debug menu's
-- "Day-night: set the look"), saved as day-night/<view>_<look>.jpg. Each look's views together (one switch each).
local function setLook(look: string)
	dbg("SetDayLook", { Look = look })
	local Lighting = game:GetService("Lighting")
	waitFor(function()
		return Lighting:GetAttribute("LightingPreset") == look
	end, 8)
	task.wait(1.4) -- (the rest of the switch's fade)
end
for _, look in require(ReplicatedStorage.LightingConfig).Cycle.Order do
	local name = string.lower(look)
	-- (no buildings first: the low blocks would break before their shot; the maxed plot last)
	shot(`day-night/tapping_spot_{name}`, function()
		setLook(look)
		onlyBuildings({})
		freshBlock(LAYER_LEVELS[2], rarityCreature("Rare"))
		home()
		follow(Vector3.new(4, 7, 12), Vector3.new(0, 3, -16), 60)
		return { Wait = 3 }
	end)
	shot(`day-night/legendary_aura_{name}`, function()
		setLook(look)
		freshBlock(LAYER_LEVELS[2], rarityCreature("Legendary"))
		hold(plotPoint(11, 40, 15), plotPoint(0, 0, 12), 55)
		return { Wait = 3 }
	end)
	shot(`day-night/tapping_spot_phone_{name}`, function()
		setLook(look)
		freshBlock(LAYER_LEVELS[2], rarityCreature("Rare"))
		home()
		staging.hud = true
		follow(Vector3.new(4, 7, 12), Vector3.new(0, 3, -16), 60)
		return { Wait = 3 }
	end, { "844x390" })
	shot(`day-night/ice_comet_{name}`, function()
		setLook(look)
		staging.hud = false
		ensureComet()
		local spot = cometSpot()
		standAt(spot + Vector3.new(5, 4, 22), spot)
		hold(spot + Vector3.new(14, 11, 30), spot + Vector3.new(0, 3, 0), 55)
		return { Wait = 2.5 }
	end)
	shot(`day-night/plaza_{name}`, function()
		setLook(look)
		standAt(Vector3.new(0, 6, 30), Vector3.zero)
		hold(Vector3.new(0, 55, 95), Vector3.new(0, 4, 0), 65)
		return { Wait = 4 }
	end)
	shot(`day-night/across_the_ring_{name}`, function()
		setLook(look)
		release()
		hold(Vector3.new(0, 260, 330), Vector3.new(0, 0, 0), 60)
		return { Wait = 5 }
	end)
	shot(`day-night/maxed_plot_{name}`, function()
		setLook(look)
		for _, building in BuildingConfig.Buildings do
			dbg("SetBuilding", { Building = building.Id, Count = 100, Upgrades = 5 })
		end
		dbg("SetBlockLevel", { Level = 400 })
		home()
		hold(plotPoint(-30, 75, 55), plotPoint(0, -5, 4), 60)
		return { Wait = 4 }
	end)
end

-- World dressing (docs/GAME_DESIGN.md "World dressing"): the world/ views (the same cameras) in each look, with the
-- seasonal set on and off, and a phone's view of the plaza and of your plot. Opt-in (`python tools/visual_review.py
-- world-dressing --out DIR`): the before and after sets in store-assets/visual-review/world-dressing/. Before the
-- dressing (no "World: the seasonal set" debug action) the Christmas event's switch stands in for the set.
local function setSeasonal(on: boolean)
	if workspace:GetAttribute("VisualReviewSeasonal") == on then
		return
	end
	dbg("ChristmasSwitch", { State = "On" })
	local result = dbg("WorldSeasonal", { State = if on then "On" else "Off" })
	if not on and (type(result) ~= "table" or result.ok == false) then
		dbg("ChristmasSwitch", { State = "Off" })
	end
	waitFor(function()
		return (workspace:FindFirstChild("Christmas") ~= nil) == on
	end, 8)
	task.wait(2)
	workspace:SetAttribute("VisualReviewSeasonal", on)
end
local DRESSING_VIEWS = {
	{ "overview_plaza", function()
		standAt(Vector3.new(0, 6, 30), Vector3.zero)
		hold(Vector3.new(0, 55, 95), Vector3.new(0, 4, 0), 65)
		return 4
	end },
	{ "overview_ring", function()
		hold(Vector3.new(0, 260, 330), Vector3.new(0, 0, 0), 60)
		return 5
	end },
	{ "plot_walls_and_stage", function()
		hold(plotPoint(-72, 78, 40), plotPoint(-10, 0, 2), 60)
		return 3
	end },
	{ "plot_gate_and_name_boards", function()
		hold(plotPoint(10, 92, 16), plotPoint(0, 50, 9), 55)
		return 3
	end },
	{ "terrain_pines_sky", function()
		hold(Vector3.new(120, 80, 260), Vector3.new(0, 20, 0), 70)
		return 4
	end },
}
for _, seasonal in { false, true } do
	local tag = if seasonal then "seasonal_on" else "seasonal_off"
	for _, look in require(ReplicatedStorage.LightingConfig).Cycle.Order do
		local name = string.lower(look)
		for _, view in DRESSING_VIEWS do
			shot(`world-dressing/{view[1]}_{name}_{tag}`, function()
				staging.hud = false
				setSeasonal(seasonal)
				setLook(look)
				return { Wait = view[2]() }
			end)
		end
		shot(`world-dressing/phone_plaza_{name}_{tag}`, function()
			setSeasonal(seasonal)
			setLook(look)
			staging.hud = true
			standAt(Vector3.new(0, 6, 44), Vector3.zero)
			hold(Vector3.new(-6, 16, 66), Vector3.new(0, 6, 0), 70)
			return { Wait = 4 }
		end, { "844x390" })
		shot(`world-dressing/phone_plot_{name}_{tag}`, function()
			setSeasonal(seasonal)
			setLook(look)
			staging.hud = true
			home()
			hold(plotPoint(6, 74, 22), plotPoint(0, 0, 4), 65)
			return { Wait = 4 }
		end, { "844x390" })
	end
end

-- UI: the HUD, every window and tab (desktop and both phone sizes), popups and moments.
shot("ui/hud", function()
	home()
	uiCamera()
	return { Wait = 2 }
end, PHONES)
-- (the "!" bubble on REBIRTH once a rebirth is ready)
shot("ui/hud_rebirth_ready", function()
	dbg("SetBlockLevel", { Level = 31 })
	home()
	uiCamera()
	return { Wait = 2 }
end, PHONES)
-- Mid-chip: real clicks on your block, so ice flakes chip off the end of the bar's fill and its edge glints.
shot("ui/hud_chip", function()
	dbg("SetBlockLevel", { Level = 40 }) -- (a big block, so the taps don't break it, half broken: the fill's edge in view)
	task.wait(3.5)
	dbg("SetBlockHp", { Percent = 55 })
	home()
	uiCamera()
	task.wait(1.5)
	local view = workspace.ClientIce:FindFirstChild("IceView" .. plotIndex())
	local block = view and view:FindFirstChild("IceBlock")
	local taps = {}
	if block then
		for i = 1, 8 do
			local point = camera:WorldToScreenPoint(block.Position + Vector3.new((i % 3 - 1) * 1.5, (i % 2) * 2, 0))
			table.insert(taps, { math.floor(point.X), math.floor(point.Y) })
		end
	end
	return { TapAt = taps, Wait = 0.5 }
end, PHONES)
-- In the plaza: no block bar, the crystal counter bottom left.
shot("ui/hud_plaza", function()
	standAt(Vector3.new(0, 6, 30), Vector3.zero)
	follow(Vector3.new(4, 7, 12), Vector3.new(0, 3, -16), 60)
	return { Wait = 2 }
end, PHONES)
-- The Ice Comet on the screen (IceComet.client): the announcement as it lands, its chip at the top, the burst when your
-- tap gives you Comet Power, and the golden block bar while it lasts.
local function cometPower()
	local now = workspace:GetServerTimeNow()
	if (me:GetAttribute("CometPowerEndsAt") or 0) - now > 25 then
		return
	end
	ensureComet(true)
	local spot = cometSpot()
	standAt(spot + Vector3.new(0, 4, 10), spot)
	task.wait(0.5)
	ReplicatedStorage.CometTap:FireServer()
	local id = workspace.IceComet:GetAttribute("Id")
	waitFor(function()
		return me:GetAttribute("CometTapped") == id
	end, 3)
end
-- (no buildings and a deep block, so no rescue's banner or Book card goes first: the announcement waits for those)
shot("ui/comet_announcement", function()
	onlyBuildings({})
	dbg("SetBlockLevel", { Level = 400 })
	standAt(Vector3.new(30, 6, 40), Vector3.zero)
	follow(Vector3.new(4, 7, 12), Vector3.new(0, 3, -16), 60)
	task.wait(4) -- (any card already on its way finishes)
	ensureComet(true)
	return { Wait = 0.8 }
end, PHONES)
-- The same seen from your plot: the block bar and chips above it, and the Go! button (to the comet's crater).
shot("ui/comet_announcement_go", function()
	onlyBuildings({})
	dbg("SetBlockLevel", { Level = 400 })
	home()
	uiCamera()
	task.wait(4) -- (any card already on its way finishes)
	ensureComet(true)
	return { Wait = 0.8 }
end, PHONES)
shot("ui/comet_chip", function()
	home()
	uiCamera()
	ensureComet(true)
	waitFor(function()
		local chip = me.PlayerGui.HUD.Root.Chips:FindFirstChild("CometChip")
		return chip ~= nil and chip.Visible
	end, 20)
	return { Wait = 1 }
end, PHONES)
shot("ui/comet_power_burst", function()
	ensureComet(true)
	local spot = cometSpot()
	standAt(spot + Vector3.new(0, 4, 10), spot)
	follow(Vector3.new(4, 7, 14), Vector3.new(0, 3, -16), 60)
	task.wait(0.5)
	ReplicatedStorage.CometTap:FireServer()
	return { Wait = 0.45 }
end, PHONES)
shot("ui/hud_comet_power", function()
	cometPower()
	dbg("SetBuilding", { Building = "IceDrill", Count = 50, Upgrades = 3 })
	dbg("SetBlockLevel", { Level = 26 })
	home()
	uiCamera()
	return { Wait = 3 }
end, PHONES)
-- Pets behind an open window: the four giants and three smaller pets following you, the camera just behind you. Every
-- pet the window covers fades evenly, all of it (meshes, glow, far version, Santa hat, light and particles), and the
-- creature in your ice block keeps no sharp outline over the blurred world.
local GIANTS_AND_FRIENDS = { "AuroraFox", "SpiritWhale", "FrostDragonHatchling", "SnowPhoenix", "MiniYeti", "SealPup", "SnowBunny" }
local function equipGiantsAndFriends()
	if (me:GetAttribute("Rebirths") or 0) < 10 then
		dbg("SetRebirths", { Rebirths = 10 }) -- (every rank's pet slot: seven pets out)
	end
	local uids, wanted = {}, {}
	for _, id in GIANTS_AND_FRIENDS do
		local pet = petOf(id, false)
		if pet then
			table.insert(uids, pet.Uid)
			wanted[pet.Uid] = true
		end
	end
	local equipped = progress().Equipped or {}
	local same = #equipped == #uids
	for _, uid in equipped do
		same = same and wanted[uid] == true
	end
	if not same then -- (re-equipping rebuilds every pet: only when it changed)
		equipOnly(uids)
		task.wait(2)
	end
end
local function windowButton(window: string): string
	return if window == "Settings" then guiPath("HUD.Root.SettingsButton") else menu(window)
end
local BEHIND_CAMERA = {
	close = { Vector3.new(4, 11, 20), Vector3.new(0, 4, -6), 60 },
	far = { Vector3.new(4, 26, 50), Vector3.new(0, 2, -12), 55 },
}
for _, window in WINDOWS do
	shot(`ui/window_{string.lower(window)}`, function()
		if window == "Pets" then
			equipGiantsAndFriends() -- (every slot filled: the four giants and three smaller pets)
			-- the best pet locked, so its card wears the padlock (PetRequest "Lock" toggles it: only when it isn't yet)
			local best = PetRules.Sorted(pets())[1]
			if best and not best.Locked then
				pcall(function()
					ReplicatedStorage.PetRequest:InvokeServer("Lock", best.Uid)
				end)
				task.wait(0.5)
			end
		end
		if window == "Build" then
			-- the first cards at different tiers: each shows its tier's picture and the next tier's silhouette (the
			-- Heat Lamp's next is its dark tower, lit purple); the block at level 400 is far too tough to break
			for id, count in { IcePickPost = 30, HeatLamp = 60, ChiselMill = 12, IceDrill = 3 } do
				dbg("SetBuilding", { Building = id, Count = count, Upgrades = 0 })
			end
			dbg("AddCrystals", { Amount = 5e6 })
		else
			onlyBuildings({}) -- (the other windows: a calm plot again)
		end
		home()
		uiCamera()
		-- (a window remembers its last tab, and the previous size's shot ended on the last one: open on the first)
		local clicks = { menu(window) }
		local tabs = tabsOf(window)
		if tabs[1] then
			table.insert(clicks, tabs[1])
		end
		return { Clicks = clicks, Close = { closeOf(window) }, Wait = 1.5, Tabs = window }
	end, PHONES)
end

-- The Pets window's other states: "Delete all below" (the delete button with no pet picked) and a pet picked (its card
-- ringed in gold, its actions lit; the card is clicked again after the shot, so no pet stays picked) at Rebirth 2, so
-- three slots are locked and show the ranks that open them (the next shot's equipGiantsAndFriends puts Rebirth 10 back).
local function petsWindowState()
	equipGiantsAndFriends()
	onlyBuildings({})
	home()
	uiCamera()
end
shot("ui/window_pets_cleanup", function()
	petsWindowState()
	return { Clicks = { menu("Pets"), guiPath("PetsWindow.Root.Panel.Box.Content.Actions.Delete") }, Close = { closeOf("Pets") }, Wait = 1.5 }
end, PHONES)
shot("ui/window_pets_picked", function()
	petsWindowState()
	dbg("SetRebirths", { Rebirths = 2 })
	task.wait(1)
	local first = PetRules.Sorted(pets())[1]
	local pick = guiPath(`PetsWindow.Root.Panel.Box.Content.Grid.{first.Uid}.Card.Pick`) -- (each card in its cell)
	return { Clicks = { menu("Pets"), pick }, Close = { pick, closeOf("Pets") }, Wait = 1.5 }
end, PHONES)
-- The cards in every rarity's colour (debug PetsSample: one pale pet of each rarity, the Mythic equipped, the
-- Legendary locked, a Golden pet, five Snow Bunnies for "Golden ready"), three shots down the list (a window shows a
-- row or so): from the Mythic, from the Seal Pup (picked: the selected look), from the first Snow Bunny ("Golden ready";
-- the last pet if the bunny shares the Seal Pup's row). This replaces the Studio save's pets; the other shots give what
-- they need again.
for row = 1, 3 do
	shot(`ui/window_pets_rarities{if row > 1 then "_row" .. row else ""}`, function()
		dbg("SetRebirths", { Rebirths = 10 })
		local before = (pets()[1] or {}).Uid
		dbg("PetsSample")
		local asked = os.clock() -- (the sample's new uids reach the client a moment later: wait for them, or the
		while (pets()[1] or {}).Uid == before and os.clock() - asked < 5 do -- clicks below would name cards that are gone)
			task.wait(0.1)
		end
		onlyBuildings({})
		home()
		uiCamera()
		task.wait(1)
		local sorted = PetRules.Sorted(pets())
		local uidOf = {}
		for _, pet in sorted do
			uidOf[pet.CreatureId] = uidOf[pet.CreatureId] or pet.Uid
		end
		local last = sorted[#sorted]
		task.spawn(function() -- (once the window shows: keep its list scrolled to the row's pet until after the capture)
			local window = me.PlayerGui:WaitForChild("PetsWindow", 10)
			local root = window and window:FindFirstChild("Root")
			local started = os.clock()
			while root and not root.Visible and os.clock() - started < 10 do
				task.wait(0.05)
			end
			local grid = window and window:FindFirstChild("Grid", true)
			if not (grid and grid:IsA("ScrollingFrame")) then
				return
			end
			local function cellOf(uid)
				return uid and grid:FindFirstChild(uid)
			end
			local opened = os.clock() -- (the cards are built once the window opens: wait for the sample's)
			while not cellOf(uidOf.AuroraFox) and os.clock() - opened < 5 do
				task.wait(0.05)
			end
			task.wait(0.2)
			local cell = cellOf(uidOf.AuroraFox)
			if row == 2 then
				cell = cellOf(uidOf.SealPup)
			elseif row == 3 then
				local seal, bunny = cellOf(uidOf.SealPup), cellOf(uidOf.SnowBunny)
				cell = if seal and bunny and math.abs(bunny.AbsolutePosition.Y - seal.AbsolutePosition.Y) > 3 then bunny else cellOf(last and last.Uid)
			end
			if not cell then
				return
			end
			-- (CanvasPosition is in screen pixels, after the window's UIScale: the cell's own place on the canvas, measured
			-- once: measured every frame, its rounding crept the list down to its end)
			local top = cell.AbsolutePosition.Y - grid.AbsolutePosition.Y + grid.CanvasPosition.Y
			local target = Vector2.new(0, math.max(0, top - 6))
			local held = os.clock()
			while os.clock() - held < 5 do
				grid.CanvasPosition = target
				task.wait()
			end		end)
		local clicks, close = { menu("Pets") }, { closeOf("Pets") }
		if row == 2 and uidOf.SealPup then
			local pick = guiPath(`PetsWindow.Root.Panel.Box.Content.Grid.{uidOf.SealPup}.Card.Pick`)
			table.insert(clicks, pick)
			table.insert(close, 1, pick) -- (picked again before closing: no pet stays picked)
		end
		return { Clicks = clicks, Close = close, Wait = 2.5 }
	end, PHONES)
end

shot("ui/giant_behind_window", function()
	equipGiantsAndFriends()
	home()
	local view = BEHIND_CAMERA.close
	follow(view[1], view[2], view[3])
	return { Clicks = { menu("Pets") }, Close = { closeOf("Pets") }, Wait = 2 }
end, PHONES)
-- (every window, close and far, by day and at night: `python tools/visual_review.py behind-windows`, not in a full run)
local ALL_WINDOWS = { "Pets", "Book", "Shop", "Upgrades", "Build", "Rebirth", "Advent", "Codes", "Settings" }
for _, look in { "Day", "Night" } do
	for _, distance in { "close", "far" } do
		for _, window in ALL_WINDOWS do
			shot(`behind-windows/{string.lower(window)}_{distance}_{string.lower(look)}`, function()
				if game:GetService("Lighting"):GetAttribute("LightingPreset") ~= look then
					setLook(look)
				end
				equipGiantsAndFriends()
				if not me:GetAttribute("BehindWindowsHome") then
					me:SetAttribute("BehindWindowsHome", true)
					home()
				end
				local view = BEHIND_CAMERA[distance]
				follow(view[1], view[2], view[3])
				return { Clicks = { windowButton(window) }, Close = { closeOf(window) }, Wait = 1.8 }
			end, PHONES)
		end
	end
end
-- The PLOT button: from the plaza, a real click; the player lands at the tapping spot (the snow poof is over by the capture).
shot("ui/plot_teleport", function()
	standAt(Vector3.new(0, 6, 30), Vector3.zero)
	release()
	follow(Vector3.new(4, 7, 12), Vector3.new(0, 3, -16), 60)
	teleportReady() -- (the click below is the teleport)
	return { Clicks = { menu("Plot") }, Wait = 0.35 }
end)
-- The Rebirth screen ready to rebirth, with numbers in every card: rebirth 2 (Frost Finder) -> 3 (Glacier Diver, which
-- opens a pet slot and Layer 6), 12 Frost Cores, about 3 billion crystals this run (+14 cores).
shot("ui/window_rebirth_ready", function()
	dbg("SetRebirths", { Rebirths = 2 })
	local cores = me:GetAttribute("FrostCores") or 0
	if cores < 12 then
		dbg("AddFrostCores", { Amount = 12 - cores })
	end
	dbg("SetBlockLevel", { Level = 31 })
	if (progress().CrystalsThisRun or 0) < 2.8e9 then
		dbg("AddCrystals", { Amount = 3e9 })
	end
	home()
	uiCamera()
	return { Clicks = { menu("Rebirth") }, Close = { closeOf("Rebirth") }, Wait = 1.5 }
end, PHONES)
-- The Rebirth screen before the rebirth level: the same rebirth 2 -> 3, the bar part way (level 12 of 31) and the
-- button greyed.
shot("ui/window_rebirth_not_ready", function()
	dbg("SetRebirths", { Rebirths = 2 })
	local cores = me:GetAttribute("FrostCores") or 0
	if cores < 12 then
		dbg("AddFrostCores", { Amount = 12 - cores })
	end
	dbg("SetBlockLevel", { Level = 12 })
	home()
	uiCamera()
	return { Clicks = { menu("Rebirth") }, Close = { closeOf("Rebirth") }, Wait = 1.5 }
end, PHONES)
-- A HUD button wherever it is now (DAILY and INVITE move to the right-hand column on touch screens).
local function hudButton(name: string): string
	local hud = me.PlayerGui:FindFirstChild("HUD")
	local found = hud and hud:FindFirstChild(name .. "Button", true)
	return if found then (string.gsub(found:GetFullName(), "^Players%.", "game.Players.")) else menu(name)
end
-- The daily calendar: today's day ready (day 4 of the second week), then claimed.
shot("ui/window_daily", function()
	dbg("DailySetDay", { Day = 4, Weeks = 1 })
	home()
	uiCamera()
	return { Clicks = { hudButton("Daily") }, Close = { closeOf("Daily") }, Wait = 1.5 }
end, PHONES)
shot("ui/window_daily_claimed", function()
	dbg("DailySetDay", { Day = 4, Weeks = 1 })
	dbg("DailyClaimNow")
	home()
	uiCamera()
	task.wait(4) -- (the claim's reward moment passes)
	return { Clicks = { hudButton("Daily") }, Close = { closeOf("Daily") }, Wait = 1.5 }
end, PHONES)
-- The advent calendar on 7 December with the first doors open.
shot("ui/window_advent", function()
	dbg("AdventPretendDay", { Day = 7 })
	home()
	uiCamera()
	return { Clicks = { hudButton("Advent") }, Close = { closeOf("Advent") }, Wait = 1.5 }
end, PHONES)
shot("ui/window_settings", function()
	home()
	uiCamera()
	return { Clicks = { guiPath("HUD.Root.SettingsButton") }, Close = { closeOf("Settings") }, Wait = 1.5 }
end, PHONES)
shot("ui/offline_earnings_popup", function()
	home()
	uiCamera()
	dbg("SetBlockLevel", { Level = 400 }) -- (first: a block the buildings can't break, so no rescue banners over the screen)
	dbg("SetBuilding", { Building = "HeatLamp", Count = 25, Upgrades = 2 }) -- (income to earn while away)
	task.wait(3) -- (any banner already showing passes)
	dbg("OfflineEarningsNow", { Seconds = 5400 })
	-- (the screen opens about a second after the payout and counts up for 0.9 s: wait for the final amount, so x2 reads
	-- as exactly double it)
	return { Wait = 3, Close = { closeOf("OfflineEarnings") } }
end, PHONES)
shot("ui/shatter_offer_normal", function()
	freshBlock(15, "SnowBunny")
	uiCamera()
	return { Wait = 3.5 } -- (the new-layer banner passes first)
end, PHONES)
shot("ui/shatter_offer_rare", function()
	freshBlock(15, "AuroraFox")
	uiCamera()
	return { Wait = 1.5 }
end, PHONES)


shot("ui/toast_notice", function()
	home()
	uiCamera()
	ReplicatedStorage.RedeemCode:InvokeServer("NOTACODE")
	dbg("SimulateReceipt", { Product = "CrystalPouch", GiftTo = 0 })
	return { Wait = 0.8 }
end, PHONES)
shot("ui/server_frost_rush", function()
	home()
	uiCamera()
	dbg("SimulateReceipt", { Product = "ServerFrostRush", GiftTo = 0 })
	return { Wait = 1 }
end, PHONES)
shot("ui/update_screen", function()
	home()
	uiCamera()
	dbg("PreviewUpdateScreen")
	return { Wait = 1.2 }
end, PHONES)




shot("ui/rebirth_frost_over", function()
	dbg("SetBlockLevel", { Level = 31 })
	home()
	uiCamera()
	task.wait(1)
	ReplicatedStorage.RebirthRequest:InvokeServer("Rebirth")
	return { Wait = 0.6 }
end, PHONES)

-- Gamepad (StudioGamepad on: UIKit treats input as a controller's; the PC layout at a PC monitor's sizes): the gold
-- selection rim on what A would press. Every window opens with its first control selected; the HUD with PLOT, Shatter
-- Now and the comet's GO! selected; the debug window; and a TV (StudioTenFoot: the bigger ten-foot scale).
local GAMEPAD = { "1920x1080", "1366x768" }
local function selectGui(relative: string)
	local node: Instance? = me.PlayerGui
	for name in string.gmatch(relative, "[^%.]+") do
		node = node and node:FindFirstChild(name)
	end
	game:GetService("GuiService").SelectedObject = node :: GuiObject?
	return node
end
shot("gamepad/hud_plot", function()
	home()
	uiCamera()
	task.wait(1)
	selectGui("HUD.Root.PlotHolder.PlotButton")
	return { Wait = 1.2 }
end, GAMEPAD)
for _, window in WINDOWS do
	shot(`gamepad/window_{string.lower(window)}`, function()
		home()
		uiCamera()
		return { Clicks = { menu(window) }, Close = { closeOf(window) }, Wait = 1.5, Tabs = if window == "Upgrades" then window else nil }
	end, GAMEPAD)
end
shot("gamepad/window_settings", function()
	home()
	uiCamera()
	return { Clicks = { guiPath("HUD.Root.SettingsButton") }, Close = { closeOf("Settings") }, Wait = 1.5 }
end, GAMEPAD)
shot("gamepad/welcome_back", function()
	home()
	uiCamera()
	dbg("SetBlockLevel", { Level = 400 })
	dbg("SetBuilding", { Building = "HeatLamp", Count = 25, Upgrades = 2 })
	task.wait(3)
	dbg("OfflineEarningsNow", { Seconds = 5400 })
	return { Wait = 1.8, Close = { closeOf("OfflineEarnings") } }
end, GAMEPAD)
shot("gamepad/shatter_now", function()
	freshBlock(15, "SnowBunny")
	uiCamera()
	task.wait(3) -- (the new-layer banner passes first)
	selectGui("ShatterOffer.Root.Offer.ShatterNowButton")
	return { Wait = 1 }
end, GAMEPAD)
shot("gamepad/comet_go", function()
	onlyBuildings({})
	dbg("SetBlockLevel", { Level = 400 })
	home()
	uiCamera()
	task.wait(4) -- (any card already on its way finishes)
	ensureComet(true)
	waitFor(function()
		local go = me.PlayerGui:FindFirstChild("GoButton", true)
		return go ~= nil and go.Visible and go.AbsoluteSize.X > 0
	end, 8)
	local go = me.PlayerGui:FindFirstChild("GoButton", true)
	game:GetService("GuiService").SelectedObject = go
	return { Wait = 0.5 }
end, GAMEPAD)
shot("gamepad/debug_window", function()
	staging.tools = true
	stage()
	home()
	uiCamera()
	return { Clicks = { guiPath("DebugMenu.DebugButton") }, Close = { guiPath("DebugMenu.Panel.Close") }, Wait = 1 }
end, { "1920x1080" }) -- (the debug window places itself on the real viewport, not a pretend screen)
-- A TV across the room (a console): the HUD and a window at the ten-foot scale, still fitting the screen.
shot("gamepad/tv_hud", function()
	workspace:SetAttribute("StudioTenFoot", true)
	home()
	uiCamera()
	task.wait(1)
	selectGui("HUD.Root.Menu.Grid.BuildButton")
	return { Wait = 1.2 }
end, { "1920x1080" })
shot("gamepad/tv_window_shop", function()
	workspace:SetAttribute("StudioTenFoot", true)
	home()
	uiCamera()
	return { Clicks = { menu("Shop") }, Close = { closeOf("Shop") }, Wait = 1.5 }
end, { "1920x1080" })

-- The tutorial's spotlight (a fresh save): the screen dark but for the cut-out, the step's words beside it.
-- Step 1 keeps the old shot's name (the gallery compares it with the old pointing finger).
local function tutorialAt(step: number)
	staging.tutorial = true
	dbg("ResetSave")
	task.wait(3)
	home()
	uiCamera()
	if step == 2 then
		dbg("AddCrystals", { Amount = 20 }) -- (15 crystals move step 1 on)
	elseif step == 4 then
		dbg("SetTutorialStep", { Step = 4 })
		petOf("SnowBunny", false) -- (a first pet to equip; nothing auto-equips during the tutorial)
	end
	task.wait(1.5)
end
-- A shot that leaves a window open under the spotlight (its close button is locked): the tutorial ends just
-- after the capture, so the window's close button works again and the next shot starts clean.
local function endTutorialAfter(seconds: number)
	task.delay(seconds, function()
		dbg("SetTutorialStep", { Step = 6 })
	end)
end
shot("ui/tutorial_pointer_step1", function()
	tutorialAt(1)
	return { Wait = 2 }
end, PHONES)
shot("ui/tutorial_step2_build", function()
	tutorialAt(2)
	return { Wait = 1 }
end, PHONES)
shot("ui/tutorial_step2_buy", function()
	tutorialAt(2)
	endTutorialAfter(4.5)
	return { Clicks = { menu("Build") }, Wait = 1.2, After = 3.5, Close = { closeOf("Build") } }
end, PHONES)
shot("ui/tutorial_step4_pets", function()
	tutorialAt(4)
	return { Wait = 1 }
end, PHONES)
shot("ui/tutorial_step4_equip", function()
	tutorialAt(4)
	endTutorialAfter(4.5)
	return { Clicks = { menu("Pets") }, Wait = 1.2, After = 3.5, Close = { closeOf("Pets") } }
end, PHONES)

-- A full inventory makes room (PetRules.Admit): the "Made room" toast with both pictures, after the rescue banner.
shot("ui/made_room_toast", function()
	home()
	uiCamera()
	dbg("FillPets", { Count = 50, Locked = "Off" })
	dbg("PickCreature", { Creature = "FrostDragonHatchling" })
	task.wait(6) -- (the block's sled ride)
	dbg("ForceRescue")
	-- the toast waits for the rescue banner and any "Added to the Book" cards: capture once it's on screen
	local started = os.clock()
	while os.clock() - started < 30 do
		local banners = me.PlayerGui:FindFirstChild("Banners")
		local toasts = banners and banners:FindFirstChild("Toasts", true)
		local found = false
		for _, words in (if toasts then toasts:GetDescendants() else {}) do
			if words:IsA("TextLabel") and words.Text == "Made room:" then
				found = true
			end
		end
		if found then
			break
		end
		task.wait(0.1)
	end
	return { Wait = 0.6 }
end, PHONES)
-- Too many pets: the red "Too many pets!" pill under the block bar (and the friend boost line, the offer and the menu
-- round it). The bunnies it adds are deleted again by "?cleanup" (VisualReviewPetsBefore).
shot("ui/hud_too_many_pets", function()
	if not workspace:GetAttribute("VisualReviewPetsBefore") then
		local uids = {}
		for _, pet in pets() do
			table.insert(uids, pet.Uid)
		end
		workspace:SetAttribute("VisualReviewPetsBefore", HttpService:JSONEncode(uids))
	end
	dbg("FillPets", { Count = CreatureConfig.Pets.InventorySize + 3, Locked = "Off" })
	freshBlock(15, "AuroraFox")
	uiCamera()
	return { Wait = 1.5 }
end, PHONES)
-- (one server message at a time: the last size's is still up for its 8-10 s; wait for it to go)
local function noServerMessage()
	local started = os.clock()
	while os.clock() - started < 15 do
		local gui = me.PlayerGui:FindFirstChild("ServerMessage")
		local panel = gui and gui:FindFirstChild("Panel", true)
		if not (panel and panel.Visible) then
			return
		end
		task.wait(0.2)
	end
end
shot("ui/server_message", function()
	home()
	uiCamera()
	noServerMessage()
	dbg("PreviewRestartWarning")
	return { Wait = 1.2 }
end, PHONES)
-- The admin window's Announce: the message panel every player in the server sees (Announcements, ServerNotices.client).
shot("ui/server_announce", function()
	home()
	uiCamera()
	noServerMessage()
	ReplicatedStorage.AdminRequest:InvokeServer("Run", {
		Action = "Announce", Args = { Text = "Double crystals weekend starts now. Have fun!" }, Confirmed = true,
	})
	return { Wait = 1.2 }
end, PHONES)

-- The "Added to the Book" moment (BookMoment.client): a creature not in the book yet is given, its card pops in
-- with the NEW! sticker, flies into the BOOK button; a page's last creature brings the "Page complete!" flourish.
local function unseen(golden: boolean): string?
	local data = progress()
	for _, creature in CreatureConfig.Creatures do
		local seen = (data.BookSeen or {})[creature.Id]
		if golden then
			if seen and not (data.BookGolden or {})[creature.Id] then
				return creature.Id
			end
		elseif not seen or seen == 0 then
			return creature.Id
		end
	end
	return nil
end
local function bookRoot(): Frame?
	local gui = me.PlayerGui:FindFirstChild("BookMoment")
	return gui and gui:FindFirstChild("Root")
end
local function bookCard(): GuiObject?
	local root = bookRoot()
	return root and root:FindFirstChild("BookCard")
end
local function bannerTitle(): string?
	local banners = me.PlayerGui:FindFirstChild("Banners")
	local big = banners and banners.Root:FindFirstChild("Big")
	return if big and big.Visible then big.Title.Text else nil
end
-- Waits until no card or banner has shown for a moment (queued cards leave short gaps between them).
local function bookQuiet(seconds: number)
	local quietSince = os.clock()
	local deadline = os.clock() + seconds
	while os.clock() < deadline do
		if bookCard() ~= nil or bannerTitle() ~= nil then
			quietSince = os.clock()
		elseif os.clock() - quietSince > 1.4 then
			return
		end
		task.wait(0.1)
	end
end
-- (waits for the moments still playing from the last shot, so each shot starts calm)
local function bookCamera()
	uiCamera()
	bookQuiet(15)
end
-- The moment the shot is about, waited for in the game (a fixed wait missed it: the capture's delay varies).
local function cardStamped(): boolean
	local card = bookCard()
	local sticker = card and card:FindFirstChild("Sticker", true)
	return sticker ~= nil and sticker.Visible and math.abs(sticker.Rotation - 8) < 1
end
local function cardFlying(): boolean
	local card = bookCard()
	return card ~= nil and card.Rotation < -4 -- (the stamp jolts it to -3; the flight turns it to -12)
end
shot("book/card", function()
	bookCamera()
	dbg("GivePet", { Creature = unseen(false), Golden = "Off" })
	waitFor(cardStamped, 8)
	return { Wait = 0 }
end, PHONES)
shot("book/fly_in", function()
	bookCamera()
	dbg("GivePet", { Creature = unseen(false), Golden = "Off" })
	waitFor(cardStamped, 8)
	waitFor(cardFlying, 4) -- (the capture lands part way through the flight)
	return { Wait = 0 }
end)
shot("book/button_after", function()
	bookCamera()
	dbg("GivePet", { Creature = unseen(false), Golden = "Off" })
	waitFor(cardFlying, 8)
	waitFor(function()
		return bookCard() == nil
	end, 4)
	return { Wait = 0 }
end)
shot("book/page_complete", function()
	bookCamera()
	-- the first page with creatures still missing: all but one of them (their cards play first), then the last one:
	-- its card, then the flourish (each run of the shot finishes another page)
	local missing = {}
	for _, rarity in RARITIES do
		for _, creature in CreatureConfig.Creatures do
			if creature.Rarity == rarity and not (progress().BookSeen or {})[creature.Id] then
				table.insert(missing, creature.Id)
			end
		end
		if #missing > 0 then
			break
		end
	end
	for index = 1, #missing - 1 do
		dbg("GivePet", { Creature = missing[index], Golden = "Off" })
	end
	task.wait(0.5)
	bookQuiet(4 * #missing)
	dbg("GivePet", { Creature = missing[#missing] or "SnowBunny", Golden = "Off" })
	waitFor(function()
		return bannerTitle() == "Page complete!"
	end, 10)
	return { Wait = 0.2 }
end, PHONES)
shot("book/golden_card", function()
	bookCamera()
	dbg("GivePet", { Creature = unseen(true) or "SnowBunny", Golden = "On" })
	waitFor(cardStamped, 8)
	return { Wait = 0 }
end)
shot("book/window_new", function()
	bookCamera()
	task.wait(3)
	return { Clicks = { menu("Book") }, Wait = 1.6, Close = { closeOf("Book") } }
end, PHONES)

-- The Rare and Epic pages (five creatures each since 2026-11-29): do they still fit, on a PC and a phone?
for _, page in { "Rare", "Epic" } do
	shot(`book/page_{page}`, function()
		for _, creature in CreatureConfig.Creatures do
			if creature.Rarity == page and creature.FirstLayer <= 3 then
				petOf(creature.Id, false) -- (some found, some still silhouettes)
			end
		end
		bookCamera()
		task.wait(1)
		return { Clicks = { menu("Book"), guiPath(`BookWindow.Root.Panel.Box.Content.Tabs.{page}Tab`) }, Wait = 1.2, Close = { closeOf("Book") } }
	end, PHONES)
end

-- Effects: tapping, crystals flying, the rushes, reduced effects on and off.
shot("effects/tap_feedback", function()
	freshBlock(400, "SnowBunny")
	follow(Vector3.new(4, 6, 10), Vector3.new(0, 3, -14), 55)
	for _ = 1, 6 do
		ReplicatedStorage.TapBatch:FireServer(1)
		task.wait(0.12)
	end
	return { Wait = 0.1, TapWhileShooting = true }
end)
-- Your click on the ice: the white burst and the hit's damage number popping out of it (real mouse clicks on the block).
shot("effects/click_burst", function()
	dbg("SetToolTier", { Tier = 10 }) -- (a bigger number)
	freshBlock(400, "SnowBunny")
	home()
	blockShot(true)
	task.wait(1.5)
	local centre = MapConfig.BlockBase(plotIndex()).Position + Vector3.new(0, 6, 0)
	local point = camera:WorldToScreenPoint(centre)
	local taps = {}
	for _ = 1, 16 do -- (about 2.5 s of clicks; the capture happens part way through)
		table.insert(taps, { math.floor(point.X + math.random(-40, 40)), math.floor(point.Y + math.random(-30, 30)) })
	end
	return { TapAt = taps, Wait = 1.2 }
end)
-- Ice chips and pick sparks bursting out of the spot clicked (real clicks on the block's left side, close up).
shot("effects/chips_click_point", function()
	dbg("SetToolTier", { Tier = 7 }) -- (bright gold sparks, the hammer's chunky chips)
	freshBlock(400, "SnowBunny")
	home()
	-- from the tapping spot, a narrow lens on the block's front (the chips are small)
	hold(plotPoint(8, 34, 10), plotPoint(-2, 8, 6), 24)
	task.wait(3.5) -- (a layer banner from the level change passes first)
	local block = MapConfig.BlockBase(plotIndex())
	local point = camera:WorldToScreenPoint(block.Position + Vector3.new(-2, 6, 0))
	local taps = {}
	for _ = 1, 16 do
		table.insert(taps, { math.floor(point.X + math.random(-12, 12)), math.floor(point.Y + math.random(-12, 12)) })
	end
	return { TapAt = taps, Wait = 1.2 }
end)
shot("effects/crystals_flying", function()
	freshBlock(15, "GlacierOtter")
	blockShot(false)
	task.wait(3) -- (the new-layer banner passes first)
	dbg("ForceRescue")
	return { Wait = 1.1 }
end)
shot("effects/server_frost_rush", function()
	home()
	uiCamera()
	dbg("SimulateReceipt", { Product = "ServerFrostRush", GiftTo = 0 })
	return { Wait = 2.5 }
end)
for _, reduced in { false, true } do
	shot(`effects/reduced_effects_{if reduced then "on" else "off"}`, function()
		staging.hud, staging.banners = false, false -- (the world's effects only)
		setReduced(reduced)
		for _, building in BuildingConfig.Buildings do
			dbg("SetBuilding", { Building = building.Id, Count = 100, Upgrades = 5 })
		end
		hold(plotPoint(-30, 75, 55), plotPoint(0, -5, 4), 60)
		return { Wait = 3 }
	end)
end

-- Thumbnails for the game page (store-assets/launch/): real gameplay at 1920x1080, nothing on screen but the game (and
-- the rescue's own banner), bright and readable small. Roblox's rules: real gameplay only, no fake claims or prices.
-- (every pet the thumbnails use, given up front with the banners hidden, so no Book moment lands in a picture)
local THUMB_PETS = { "FrostDragonHatchling", "SnowPhoenix", "AuroraFox", "SpiritWhale", "NarwhalCalf", "SnowLeopardCub", "MammothCalf", "FrostGriffin" }
local function thumbPets()
	staging.banners = false
	for _, id in THUMB_PETS do
		petOf(id, false)
	end
	task.wait(6) -- (the Book cards and page flourishes play out unseen)
end
local function autoEquip(on: boolean)
	local settings = progress().Settings or {}
	ReplicatedStorage.SaveSettings:FireServer({ Music = settings.Music or 1, Sounds = settings.Sounds or 1,
		ReducedEffects = settings.ReducedEffects == true, AutoEquip = on, DayNight = settings.DayNight ~= false })
	task.wait(0.6)
end
local function equipFor(ids: { string })
	local uids = {}
	for _, id in ids do
		local pet = petOf(id, false)
		if pet then
			table.insert(uids, pet.Uid)
		end
	end
	equipOnly(uids)
end
-- (little or no text: the stations' floating name tags and Masterwork plates out of sight, on this client only)
local function hideWorldText()
	for _, folder in { workspace:FindFirstChild("Plots") } do
		for _, d in folder:GetDescendants() do
			if d:IsA("BillboardGui") then
				d.MaxDistance = 0.01
			end
		end
	end
end
-- (a maxed plot breaks a weak block the moment it arrives: a deep, tough block first, so no rescue banner pops up)
local function steadyBlock(creatureId: string)
	freshBlock(400, creatureId)
end
shot("thumbnails/giants_at_the_ice", function()
	staging.hud = false
	thumbPets()
	setLook("PinkDusk")
	onlyBuildings({})
	equipFor({ "FrostDragonHatchling", "SnowPhoenix", "AuroraFox", "SpiritWhale" })
	freshBlock(LAYER_LEVELS[5], "AuroraFox")
	home()
	task.wait(1)
	follow(Vector3.new(-3, 9, 21), Vector3.new(0, 3, -10), 58)
	task.wait(4)
	return { Wait = 1, TapWhileShooting = true }
end)
shot("thumbnails/rescue_moment", function()
	staging.hud = false
	thumbPets()
	autoEquip(false) -- (the rescue would equip the giants: this one shows the two new Rare pets beside you)
	staging.banners = true -- (the rescue's banner is part of the moment)
	setLook("PinkDusk")
	onlyBuildings({ IcePickPost = true, HeatLamp = true }) -- (some income, so the banner's crystals aren't 0)
	dbg("SetBuilding", { Building = "IcePickPost", Count = 10, Upgrades = 0 })
	dbg("SetBuilding", { Building = "HeatLamp", Count = 10, Upgrades = 0 })
	equipFor({ "NarwhalCalf", "SnowLeopardCub" })
	freshBlock(LAYER_LEVELS[4], "SpiritWhale") -- (Crystal Ice: bright shards)
	home()
	hideWorldText()
	task.wait(1)
	follow(Vector3.new(-3, 12, 21), Vector3.new(0, 8, -14), 60)
	task.wait(3)
	dbg("ForceRescue")
	task.delay(5, autoEquip, true)
	return { Wait = 0.9 }
end)
shot("thumbnails/busy_plot", function()
	staging.hud = false
	thumbPets()
	setLook("Day")
	steadyBlock("FrostDragonHatchling")
	for _, building in BuildingConfig.Buildings do
		dbg("SetBuilding", { Building = building.Id, Count = 100, Upgrades = 5 })
	end
	dbg("SetToolTier", { Tier = 14 })
	equipFor({ "FrostDragonHatchling", "AuroraFox", "MammothCalf", "FrostGriffin" })
	home()
	task.wait(2)
	hideWorldText()
	hold(plotPoint(-18, 44, 26), plotPoint(0, 2, 6), 62)
	task.wait(3)
	hideWorldText()
	return { Wait = 1, TapWhileShooting = true }
end)
shot("thumbnails/ice_comet", function()
	staging.hud = false
	thumbPets()
	setLook("PinkDusk")
	steadyBlock("SnowBunny")
	equipFor({ "AuroraFox", "FrostDragonHatchling" })
	ensureComet()
	local spot = cometSpot()
	release()
	local r = root()
	if r then
		r.CFrame = CFrame.lookAt(spot + Vector3.new(-6, 4, 34), spot + Vector3.new(0, 4, 0))
		local humanoid = me.Character and me.Character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid:MoveTo(spot + Vector3.new(-2, 0, 12)) -- (running to the comet)
		end
	end
	hold(spot + Vector3.new(16, 9, 36), spot + Vector3.new(-1, 4, 2), 55)
	return { Wait = 1.4 }
end)

-- The Christmas event (docs/GAME_DESIGN.md, "Christmas event"): the decorations in the plaza and on a plot by day, pink
-- dusk and night (and the plaza on both phone sizes, HUD on), a Present Block and its burst, Santa hats on the pets, the
-- advent calendar, the Settings switch, the Book's Holiday tab, and festive thumbnails (store-assets/launch/thumb_xmas_*).
-- Each turns the event on first (debug "Christmas event", this test server only).
local function christmasOn()
	if not workspace:GetAttribute("ChristmasOn") then
		dbg("ChristmasSwitch", { State = "On" })
		waitFor(function()
			return workspace:FindFirstChild("Christmas") ~= nil
		end, 8)
		task.wait(1.5)
	end
end
local XMAS_PETS = { "FrostDragonHatchling", "SpiritWhale", "GingerbreadPenguin", "JingleReindeer" }
local function xmasPets()
	staging.banners = false
	for _, id in XMAS_PETS do
		petOf(id, false)
	end
	task.wait(6) -- (the Book cards play out unseen)
	equipFor(XMAS_PETS)
end
local PLAZA_VIEW = { Vector3.new(-56, 22, 74), Vector3.new(0, 19, 0) }
for _, look in require(ReplicatedStorage.LightingConfig).Cycle.Order do
	local name = string.lower(look)
	shot(`christmas/plaza_{name}`, function()
		staging.hud = false
		christmasOn()
		setLook(look)
		standAt(Vector3.new(-30, 4, 52), Vector3.zero)
		hold(PLAZA_VIEW[1], PLAZA_VIEW[2], 62)
		return { Wait = 3 }
	end)
	shot(`christmas/plot_{name}`, function()
		staging.hud = false
		christmasOn()
		setLook(look)
		home()
		hideWorldText()
		hold(plotPoint(-34, 84, 22), plotPoint(4, 20, 9), 62)
		return { Wait = 3 }
	end)
end
-- The spawn, with the event on (it stands in front of the tree) and off (back in the middle of the plaza); no title
-- sign over it since 2026-11-30.
shot("christmas/spawn_event_on", function()
	christmasOn()
	setLook("Day")
	standAt(Vector3.new(-12, 4, 40), Vector3.new(0, 4, 20))
	hold(Vector3.new(-16, 16, 62), Vector3.new(0, 4, 18), 60)
	return { Wait = 3 }
end)
shot("christmas/spawn_event_off", function()
	if workspace:GetAttribute("ChristmasOn") then
		dbg("ChristmasSwitch", { State = "Off" })
		waitFor(function()
			return workspace:FindFirstChild("Christmas") == nil
		end, 8)
		task.wait(1.5)
	end
	setLook("Day")
	standAt(Vector3.new(-12, 4, 40), Vector3.new(0, 4, 0))
	hold(Vector3.new(-16, 16, 62), Vector3.new(0, 4, 6), 60)
	return { Wait = 3 }
end)
-- The final review sheet's world pictures (tools/contact_sheet.py -> store-assets/visual-review/FINAL_REVIEW.png): the
-- plaza and your plot, by day and at night, with the Christmas event on and off, from the same cameras. Taken only when
-- named (`python tools/visual_review.py final`).
for _, event in { "off", "on" } do -- (on last: the event is left as it was)
	for _, look in { "Day", "Night" } do
		local function eventState()
			local on = workspace:GetAttribute("ChristmasOn") == true
			if (event == "on") ~= on then
				dbg("ChristmasSwitch", { State = if event == "on" then "On" else "Off" })
				waitFor(function()
					return (workspace:FindFirstChild("Christmas") ~= nil) == (event == "on")
				end, 8)
				task.wait(1.5)
			end
		end
		shot(`final/plaza_{string.lower(look)}_event_{event}`, function()
			staging.hud = false
			eventState()
			setLook(look)
			standAt(Vector3.new(-30, 4, 52), Vector3.zero)
			hold(PLAZA_VIEW[1], PLAZA_VIEW[2], 62)
			return { Wait = 3 }
		end)
		shot(`final/plot_{string.lower(look)}_event_{event}`, function()
			staging.hud = false
			eventState()
			setLook(look)
			home()
			hideWorldText()
			hold(plotPoint(-34, 84, 22), plotPoint(4, 20, 9), 62)
			return { Wait = 3 }
		end)
	end
end
shot("christmas/plaza_phone", function()
	christmasOn()
	setLook("PinkDusk")
	standAt(Vector3.new(-30, 4, 52), Vector3.zero)
	hold(PLAZA_VIEW[1], PLAZA_VIEW[2], 62)
	return { Wait = 3 }
end, { "844x390", "667x375" })
shot("christmas/present_block", function()
	staging.hud = false
	christmasOn()
	setLook("PinkDusk")
	onlyBuildings({})
	freshBlock(LAYER_LEVELS[3], "JingleReindeer") -- (a holiday creature picked while the event is on: a Present Block)
	home()
	hold(plotPoint(12, 30, 17), plotPoint(0, 0, 10), 58)
	return { Wait = 2 }
end)
shot("christmas/present_burst", function()
	staging.hud = false
	christmasOn()
	setLook("PinkDusk")
	onlyBuildings({})
	freshBlock(LAYER_LEVELS[1], "GingerbreadPenguin")
	home()
	hold(plotPoint(12, 34, 17), plotPoint(0, 0, 10), 60)
	task.wait(2)
	dbg("ForceRescue")
	return { Wait = 0.45 }
end)
shot("christmas/santa_hats", function()
	staging.hud = false
	christmasOn()
	setLook("Day")
	xmasPets()
	steadyBlock("SnowBunny")
	home()
	task.wait(2)
	follow(Vector3.new(-4, 8, 22), Vector3.new(0, 4, -6), 60)
	return { Wait = 2 }
end)
shot("christmas/advent", function()
	christmasOn()
	dbg("AdventPretendDay", { Day = 12 })
	home()
	uiCamera()
	return { Clicks = { menu("Advent") }, Close = { closeOf("Advent") }, Wait = 1.5 }
end, PHONES)
shot("christmas/settings", function()
	christmasOn()
	home()
	uiCamera()
	return { Clicks = { guiPath("HUD.Root.SettingsButton") }, Close = { closeOf("Settings") }, Wait = 1.5 }
end, PHONES)
shot("christmas/book_holiday", function()
	christmasOn()
	petOf("GingerbreadPenguin", false)
	petOf("JingleReindeer", false)
	task.wait(4)
	home()
	uiCamera()
	return { Clicks = { menu("Book") }, Close = { closeOf("Book") }, Wait = 1.5 }
end, PHONES)
-- Festive thumbnails: real gameplay during the event, no HUD.
shot("thumbnails/xmas_tree_and_giants", function()
	staging.hud = false
	christmasOn()
	xmasPets()
	setLook("PinkDusk")
	release()
	local r = root()
	if r then
		r.CFrame = CFrame.lookAt(Vector3.new(-3, 4, -30), Vector3.new(0, 4, 0)) -- (from the south)
	end
	task.wait(2.5)
	follow(Vector3.new(-2, 7, 20), Vector3.new(0, 13, -24), 62) -- (the follow camera: the giants stay beside you, never faded)
	return { Wait = 2 }
end)
shot("thumbnails/xmas_present_block", function()
	staging.hud = false
	christmasOn()
	xmasPets()
	setLook("PinkDusk")
	for _, building in BuildingConfig.Buildings do
		dbg("SetBuilding", { Building = building.Id, Count = 0, Upgrades = 0 })
	end
	freshBlock(LAYER_LEVELS[3], "JingleReindeer")
	home()
	hideWorldText()
	task.wait(1)
	follow(Vector3.new(-3, 9, 21), Vector3.new(0, 3, -10), 58)
	task.wait(3)
	return { Wait = 1, TapWhileShooting = true }
end)
shot("thumbnails/xmas_plot_night", function()
	staging.hud = false
	christmasOn()
	xmasPets()
	setLook("Night")
	freshBlock(400, "GingerbreadPenguin")
	for _, building in BuildingConfig.Buildings do
		dbg("SetBuilding", { Building = building.Id, Count = 100, Upgrades = 5 })
	end
	home()
	task.wait(2)
	hideWorldText()
	hold(plotPoint(-26, 76, 24), plotPoint(0, 10, 8), 60)
	task.wait(2)
	hideWorldText()
	return { Wait = 1 }
end)
-- Dark tower thumbnails (Christmas): a maxed plot's colour-coded skyline at night with you and the four giants in front,
-- the same skyline from the plaza past the Christmas tree. (The rise moment: tools/thumbnail_rise.py.)
local GIANTS = { "FrostDragonHatchling", "SnowPhoenix", "AuroraFox", "SpiritWhale" }
local function maxedPlot()
	for _, building in BuildingConfig.Buildings do
		dbg("SetBuilding", { Building = building.Id, Count = 100, Upgrades = 5 })
	end
end
shot("thumbnails/xmas_tower_skyline", function()
	staging.hud = false
	christmasOn()
	thumbPets()
	setLook("Night")
	freshBlock(400, "GingerbreadPenguin")
	maxedPlot()
	equipFor(GIANTS)
	home()
	task.wait(2)
	release()
	local r = root()
	if r then
		r.CFrame = CFrame.lookAt(plotPoint(-2, 34, 4), plotPoint(-2, 0, 4)) -- (in front of the ice, looking in)
	end
	task.wait(3)
	hideWorldText()
	hold(plotPoint(5, 49, 8), plotPoint(-1, -24, 27), 64)
	task.wait(2)
	hideWorldText()
	return { Wait = 1 }
end)
shot("thumbnails/xmas_skyline_from_plaza", function()
	staging.hud = false
	christmasOn()
	thumbPets()
	setLook("Night")
	freshBlock(400, "GingerbreadPenguin")
	maxedPlot()
	equipFor(GIANTS)
	home()
	task.wait(2)
	-- on the plaza's far side from your plot, the tree between: the tree on one side, your towers past it
	local centre = MapConfig.PlotCFrame(plotIndex()).Position
	local out = Vector3.new(centre.X, 0, centre.Z).Unit
	local side = out:Cross(Vector3.yAxis)
	-- (you and your pets behind the camera, out of the picture: a long lens from the plaza's far edge)
	release()
	local r = root()
	if r then
		r.CFrame = CFrame.lookAt(-out * 50 + side * 30 + Vector3.new(0, 4, 0), centre + Vector3.new(0, 4, 0))
	end
	task.wait(4)
	hideWorldText()
	-- (beside the tree on your plot's far side: the tree fills the left, your towers stand clear past it on the right)
	hold(-out * 34 + side * 24 + Vector3.new(0, 5, 0), centre - side * 40 + Vector3.new(0, 62, 0), 48)
	task.wait(3)
	hideWorldText()
	return { Wait = 1 }
end)

-- Running --------------------------------------------------------------------------------------------

if SHOT == "?list" then
	local list = {}
	for _, entry in SHOTS do
		table.insert(list, { Name = entry.Name, Sizes = entry.Sizes })
	end
	return HttpService:JSONEncode(list)
elseif string.sub(SHOT, 1, 9) == "?prepare:" then
	local category = string.sub(SHOT, 10)
	-- the developer owns Auto Pick, which would tap the block between setup and screenshot
	dbg("RemovePass", { Pass = "AutoPick" })
	if PREPARE[category] then
		PREPARE[category]()
	end
	dbg("SetTutorialStep", { Step = 6 }) -- (the tutorial's spotlight locks the HUD; its own shots set their step)
	return "prepared " .. category
elseif SHOT == "?open" then
	-- the windows open now (after ?cleanup has shown everything again), as close-button paths: the helper closes them
	-- before a category, so a popup from joining (offline earnings) never blurs the shots
	return HttpService:JSONEncode(openWindows())
elseif SHOT == "?cleanup" then
	unfreeze() -- (a held pick swing)
	dbg("SetDayLook", { Look = "Cycle" }) -- (the day-night shots force a look)
	dbg("ClearDummyPlots") -- (the plaza shots fill the free plots)
	setReduced(false) -- (the effects shots turn it on)
	workspace:SetAttribute("VisualReviewCameraHold", nil) -- (every camera hold lets go)
	workspace:SetAttribute("VisualReviewStaging", nil) -- (and the staging step)
	release()
	-- (MCP's execute_luau puts the camera's CameraType back as it was when the script started, once the script ends:
	-- set it again just after)
	camera.CameraType = Enum.CameraType.Custom
	task.delay(0.3, function()
		camera.CameraType = Enum.CameraType.Custom
	end)
	workspace:SetAttribute("StudioScreenSize", nil)
	workspace:SetAttribute("StudioGamepad", nil)
	workspace:SetAttribute("StudioTenFoot", nil)
	-- the pets a shot added (ui/hud_too_many_pets) go again
	local before = workspace:GetAttribute("VisualReviewPetsBefore")
	if type(before) == "string" then
		local ok, uids = pcall(HttpService.JSONDecode, HttpService, before)
		if ok and type(uids) == "table" then
			local kept, extra = {}, {}
			for _, uid in uids do
				kept[uid] = true
			end
			for _, pet in pets() do
				if not kept[pet.Uid] then
					table.insert(extra, pet.Uid)
				end
			end
			if #extra > 0 then
				ReplicatedStorage.PetRequest:InvokeServer("Delete", extra)
			end
		end
		workspace:SetAttribute("VisualReviewPetsBefore", nil)
	end
	game:GetService("GuiService").SelectedObject = nil
	for _, gui in me.PlayerGui:GetChildren() do
		if gui:IsA("ScreenGui") and (gui:GetAttribute("VisualReviewHidden") or gui.Name == "HUD" or string.find(gui.Name, "Debug") or string.find(gui.Name, "Admin") or string.find(gui.Name, "Tutorial")) then
			gui.Enabled = true
			gui:SetAttribute("VisualReviewHidden", nil)
		end
	end
	return "cleaned up"
end

for _, entry in SHOTS do
	if entry.Name == SHOT then
		-- model shots hide the HUD; UI, rescue moments and effects keep it
		local category = string.split(SHOT, "/")[1]
		staging.hud = not (category == "buildings" or category == "tools" or category == "ice" or category == "pets" or category == "world" or category == "day-night")
		staging.tutorial = false
		staging.tools = false
		workspace:SetAttribute("StudioGamepad", if category == "gamepad" then true else nil)
		workspace:SetAttribute("StudioTenFoot", nil)
		-- the big moments only where they're the subject (building moments, rescues, UI, effects)
		staging.banners = not (category == "tools" or category == "ice" or category == "pets" or category == "world" or category == "day-night")
		stage()
		local preClose = openWindows()
		local result = entry.Run() or {}
		result.PreClose = preClose
		stage() -- (a shot may have changed what's hidden)
		local vp = camera.ViewportSize
		local region = regionSize()
		result.Viewport = { vp.X, vp.Y }
		result.Region = { region.X, region.Y }
		if result.Tabs then
			result.TabPaths = tabsOf(result.Tabs)
		end
		return HttpService:JSONEncode(result)
	end
end
return HttpService:JSONEncode({ Error = "no shot named " .. SHOT })
