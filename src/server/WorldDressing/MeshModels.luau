--[[
MeshModels (server): the world dressing's uploaded meshes (WorldDressingConfig.Meshes: built by
tools/blender/horizon_ice.py, uploaded as the group 921449746 with tools/upload_models.py; ids in
store-assets/world/upload_manifest.json). Nothing about them lives in the place file:
 * Load(name) -> Model?   loads the asset once (InsertService:LoadAsset: the group owns the game, so its assets load
                          with no permission grant), scales it back to studs if the import arrived at another size (the
                          config's Height against what came), makes every mesh again with AssetService:CreateMeshPartAsync
                          (Box collision: nothing touches them; Precise rendering: Automatic draws a far mesh at its
                          coarsest level, and these are only ever seen from far), styles each by its name
                          (WorldDressingConfig.MeshStyles) and returns a copy: a Model pivoted on the ground under its
                          centre, its front toward the pivot's -Z (LookVector). nil, with a warning, if it doesn't load.
 * PublishShapes() -> boolean
                          puts the small stand-in shapes (DressingShapes: DressingMound, DressingDisc) in
                          ReplicatedStorage.DressingShapes, where WorldShapes finds them on the server and every client;
                          false if they didn't load (WorldShapes then draws Roblox's own ball and cylinder).
It yields (the first load of each asset): call it from a spawned thread.
]]
local AssetService = game:GetService("AssetService")
local InsertService = game:GetService("InsertService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BuildingConfig = require(ReplicatedStorage.BuildingConfig)
local WorldDressingConfig = require(ReplicatedStorage.WorldDressingConfig)

local MeshModels = {}

local templates = {} -- [name] = Model, or false once it failed to load
local busy = {} -- [name] = true while it loads (a second caller waits)

local function style(part: MeshPart)
	local look = WorldDressingConfig.MeshStyles[part.Name]
	if not look then
		warn(`[World] no style for the mesh {part.Name}: it shows grey`)
		look = {}
	end
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	part.CastShadow = look.CastShadow ~= false
	part.TextureID = if look.Palette then BuildingConfig.PaletteTextureId else ""
	part.Color = look.Color or Color3.new(1, 1, 1)
	part.Material = look.Material or Enum.Material.SmoothPlastic
	part.Transparency = look.Transparency or 0
	part.Reflectance = look.Reflectance or 0
end

-- The mesh made again with the fidelities the far scenery wants (or the loaded one, if Roblox refuses).
local function remake(part: MeshPart): MeshPart
	local ok, made = pcall(AssetService.CreateMeshPartAsync, AssetService, part.MeshContent, {
		CollisionFidelity = Enum.CollisionFidelity.Box,
		RenderFidelity = Enum.RenderFidelity.Precise,
	})
	if not ok or not made then
		return part
	end
	made.Name = part.Name
	made.Size = part.Size
	made.CFrame = part.CFrame
	return made
end

local function load(name: string): Model?
	local entry = WorldDressingConfig.Meshes[name]
	if not entry then
		warn(`[World] no mesh model called {name}`)
		return nil
	end
	local ok, container = pcall(InsertService.LoadAsset, InsertService, entry.Id)
	if not ok then
		warn(`[World] the mesh model {name} ({entry.Id}) didn't load: {container}`)
		return nil
	end
	local parts = {}
	local top = 0
	for _, d in container:GetDescendants() do
		if d:IsA("MeshPart") then
			table.insert(parts, d)
			top = math.max(top, d.Position.Y + d.Size.Y / 2)
		end
	end
	-- (built to arrive at 1x; an import at another scale is put back by its top against the config's height)
	local factor = if entry.Height and top > 0 then top / entry.Height else 1
	factor = if factor > 50 then 100 elseif factor > 5 then 10 else 1
	local model = Instance.new("Model")
	model.Name = name
	for _, loaded in parts do
		if factor ~= 1 then
			loaded.Size /= factor
			loaded.CFrame = CFrame.new(loaded.Position / factor) * loaded.CFrame.Rotation
		end
		local part = remake(loaded)
		style(part)
		part.Parent = model
	end
	container:Destroy()
	model.WorldPivot = CFrame.identity -- (the ground under its centre, as built)
	return model
end

function MeshModels.Load(name: string): Model?
	while busy[name] do
		task.wait(0.2)
	end
	if templates[name] == nil then
		busy[name] = true
		templates[name] = load(name) or false
		busy[name] = nil
	end
	local template = templates[name]
	return if template then template:Clone() else nil
end

function MeshModels.PublishShapes(): boolean
	local model = MeshModels.Load("DressingShapes")
	if not model then
		return false
	end
	local folder = Instance.new("Folder")
	folder.Name = "DressingShapes"
	for _, part in model:GetChildren() do
		part.Parent = folder
	end
	model:Destroy()
	folder.Parent = ReplicatedStorage
	return true
end

return MeshModels
