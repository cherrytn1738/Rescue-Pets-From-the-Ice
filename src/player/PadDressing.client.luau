--[[
PadDressing.client: the build pads' dressing (WorldDressingConfig.Pads), drawn by each client for the plots near its
camera (ShowDistance; your own always). Client-only parts: nothing collides or can be clicked.
 - An empty pad (no station published on the plot: its attribute Look_<Id> is absent): a frosty outline, a rim of ice
   strips with a frost crystal at each corner. On your own plot, the next building's empty pad also shows a faint
   ghost of its first look (ReplicatedStorage.PadGhosts.<Id>, from WorldDressing/Pads; WorldDressingRules.GhostBuilding:
   one ghost, as each ghost's meshes are their own draw calls), standing where the station will, slowly breathing.
 - A built pad: two snow drifts behind it (kept inside the plot's walls) and a little lantern at each side.
Rebuilt when a plot's stations change (a building bought, a rebirth) or its owner changes.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local BuildingConfig = require(ReplicatedStorage.BuildingConfig)
local MapConfig = require(ReplicatedStorage.MapConfig)
local WorldDressingConfig = require(ReplicatedStorage.WorldDressingConfig)
local WorldDressingRules = require(ReplicatedStorage.WorldDressingRules)
local WorldShapes = require(ReplicatedStorage.WorldShapes)
local Effects = require(script.Parent:WaitForChild("Effects"))

local SETTINGS = WorldDressingConfig.Pads
local localPlayer = Players.LocalPlayer

local shown = {} -- [plot index] = { model, key, ghosts = { parts } }

local function folder(): Folder
	local parent = Effects.Folder()
	local found = parent:FindFirstChild("PadDressing")
	if not found then
		found = Instance.new("Folder")
		found.Name = "PadDressing"
		found.Parent = parent
	end
	return found
end

-- A pad's frame, as PlotService places its station: on the pad's top, facing the ice.
local function padFrame(index: number, pad): CFrame
	local at = Vector3.new(pad.X, 0.6, pad.Z)
	return MapConfig.PlotCFrame(index) * CFrame.lookAt(at, Vector3.new(0, 0.6, 0))
end

local function outline(parent: Instance, frame: CFrame, size: number)
	local o = SETTINGS.Outline
	local span = size + o.Out * 2
	for i = 0, 3 do
		local side = frame * CFrame.Angles(0, math.rad(90 * i), 0)
		local strip = WorldShapes.Part(parent, "Outline", Vector3.new(span + o.Width, o.Height, o.Width), side * CFrame.new(0, o.Height / 2 - 0.1, span / 2), o.Color, Enum.Material.Ice)
		strip.Transparency = o.Transparency
		strip.CastShadow = false
		local crystal = WorldShapes.Part(parent, "Frost", Vector3.new(o.Crystal * 0.6, o.Crystal * 1.4, o.Crystal * 0.6),
			side * CFrame.new(span / 2, o.Crystal * 0.5, span / 2) * CFrame.Angles(math.rad(14), math.rad(45), math.rad(-10)), o.Color, Enum.Material.Glass)
		crystal.Transparency = 0.2
		crystal.CastShadow = false
	end
end

local function ghost(parent: Instance, buildingId: string, frame: CFrame, parts: { BasePart })
	local holder = ReplicatedStorage:FindFirstChild("PadGhosts")
	local source = holder and holder:FindFirstChild(buildingId)
	if not source then
		return
	end
	local copy = source:Clone()
	copy.Name = "Ghost"
	copy:PivotTo(frame)
	for _, d in copy:GetDescendants() do
		if d:IsA("SurfaceAppearance") or d:IsA("Decal") or d:IsA("Texture") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide, d.CanQuery, d.CanTouch = false, false, false
			d.CastShadow = false
			d.Material = Enum.Material.Glass
			d.Color = SETTINGS.Ghost.Color
			if d.Transparency < 1 then
				d.Transparency = SETTINGS.Ghost.Transparency
				table.insert(parts, d)
			end
			if d:IsA("MeshPart") then
				d.TextureID = ""
			end
		end
	end
	copy.Parent = parent
end

-- Where a built pad's drifts and lanterns stand is WorldDressingRules.PadExtras' (plot space; the spec checks it).
local function builtDressing(parent: Instance, index: number, pad)
	local plot = MapConfig.PlotCFrame(index)
	local lantern = SETTINGS.Lantern
	for _, extra in WorldDressingRules.PadExtras(pad) do
		if extra.Kind == "Drift" then
			WorldShapes.Drift(parent, plot * extra.CFrame, SETTINGS.Drift.Size)
		else
			WorldShapes.Lantern(parent, plot * extra.CFrame, lantern.Height, lantern.Bulb)
		end
	end
end

local function keyOf(plot: Model): string
	local parts = { tostring(plot:GetAttribute("Owner") or 0) }
	for _, building in BuildingConfig.Buildings do
		table.insert(parts, if plot:GetAttribute("Look_" .. building.Id) then "1" else "0")
	end
	return table.concat(parts, ",")
end

local function clear(index: number)
	local entry = shown[index]
	if entry then
		entry.model:Destroy()
		shown[index] = nil
	end
end

local function build(index: number, plot: Model)
	clear(index)
	local mine = plot:GetAttribute("Owner") == localPlayer.UserId
	local model = Instance.new("Model")
	model.Name = "Pads" .. index
	local ghosts = {}
	local ghostId = mine and WorldDressingRules.GhostBuilding(function(id)
		return plot:GetAttribute("Look_" .. id) ~= nil
	end)
	for _, building in BuildingConfig.Buildings do
		local pad = building.Pad
		local frame = padFrame(index, pad)
		if plot:GetAttribute("Look_" .. building.Id) then
			builtDressing(model, index, pad)
		else
			-- (the outline follows the pad itself, square to the plot's walls; the ghost stands as the station will)
			outline(model, MapConfig.PlotCFrame(index) * CFrame.new(pad.X, 0.6, pad.Z), pad.Size)
			if building.Id == ghostId then
				ghost(model, building.Id, frame, ghosts)
			end
		end
	end
	model.Parent = folder()
	shown[index] = { model = model, key = keyOf(plot), ghosts = ghosts }
end

-- (the drifts are WorldShapes mounds: give the server's small stand-in shapes a moment to arrive, or they are whole balls)
ReplicatedStorage:WaitForChild("DressingShapes", 10)
local plotsFolder = Workspace:WaitForChild("Plots")

local function update()
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local eye = camera.CFrame.Position
	local mine = localPlayer:GetAttribute("PlotIndex")
	for _, plot in plotsFolder:GetChildren() do
		local index = plot:GetAttribute("Index")
		if not (plot:IsA("Model") and type(index) == "number") then
			continue
		end
		local near = index == mine or (MapConfig.PlotCFrame(index).Position - eye).Magnitude < SETTINGS.ShowDistance
		if not near then
			clear(index)
		elseif not shown[index] or shown[index].key ~= keyOf(plot) then
			build(index, plot)
		end
	end
end

local lastUpdate = 0
RunService.Heartbeat:Connect(function()
	local now = os.clock()
	if now - lastUpdate > 0.75 then
		lastUpdate = now
		update()
	end
	-- the ghosts breathe
	local ghostSettings = SETTINGS.Ghost
	local amount = ghostSettings.Transparency + ghostSettings.Breathe * math.sin(now * math.pi * 2 / ghostSettings.Seconds)
	for _, entry in shown do
		if #entry.ghosts > 0 and math.abs((entry.breath or 0) - amount) > 0.01 then
			entry.breath = amount
			for _, part in entry.ghosts do
				part.Transparency = amount
			end
		end
	end
end)
