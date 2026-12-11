--[[
HallOfFame (server, WorldDressingService): ice statues of this server's top players' best pets in the plaza
(WorldDressingConfig.HallOfFame; docs/GAME_DESIGN.md, "World dressing"). One pedestal per leaderboard
(GameConfig.Leaderboards.Boards, in order), in the gap between the paths to plots 1 and 2, facing the plaza's centre.
Every RefreshSeconds each board's top player here is the one with the most of its Field in their save
(WorldDressingRules.TopEntry: ties go to whoever joined first); on their pedestal stands their best pet
(WorldDressingRules.StatuePet: the strongest, PetRules' order) carved in frosted ice: the real pet model (PetLooks,
part-built, or a giant's far version) in one opaque ice shade, sized to the pedestal (HallOfFame.Statue), and the plate
shows the board's title, their name and the value. It's rebuilt when the top player or their best pet changes.
Opaque ice on purpose: same-material parts draw together, where see-through parts are drawn one by one. A top player
with no pet yet: a frosted crystal and their name; nobody above 0: the crystal and "Be the first!".
Workspace.WorldDressing.HallOfFame, an Atomic model (it streams in whole).
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.GameConfig)
local NumberFormat = require(ReplicatedStorage.NumberFormat)
local WorldDressingConfig = require(ReplicatedStorage.WorldDressingConfig)
local WorldDressingRules = require(ReplicatedStorage.WorldDressingRules)
local WorldShapes = require(ReplicatedStorage.WorldShapes)
local PetLooks = require(ReplicatedStorage.Pets.PetLooks)
local PlayerData = require(script.Parent.Parent.PlayerData)

local HallOfFame = {}

local SETTINGS = WorldDressingConfig.HallOfFame
local BOARDS = GameConfig.Leaderboards.Boards
local model: Model? = nil
local joined = {} -- [player] = order they joined in
local joinCount = 0
local shown = {} -- [board index] = { UserId, Text, Pet }
local carved = {} -- [creature id] = a frozen statue to clone

-- Where statue i stands: its ground frame, facing the plaza's centre.
local function spotOf(i: number): CFrame
	local spot = SETTINGS.Statues[i]
	local x, z = WorldDressingRules.PlazaPoint(spot.Degrees, spot.Radius)
	local position = Vector3.new(x, WorldShapes.PlazaTop, z)
	return CFrame.lookAt(position, Vector3.new(0, WorldShapes.PlazaTop, 0))
end

-- Turns a built pet into frosted ice: every part that shows anchored, opaque Ice in one pale shade (the eyes a deeper
-- blue, so the face still reads), textures, glow, effects and anything hidden gone; nothing touches it. A mesh pet (the
-- giants) is carved from its far version (Set "Far": bricks 2.2x bigger, a quarter of the triangles; PetLooks) and
-- keeps only its eyes of its glow: three of them in the plaza were 26k triangles and 26 draw calls in full detail.
local REMOVE = { SurfaceAppearance = true, Decal = true, Texture = true, Script = true, LocalScript = true, Sound = true,
	ParticleEmitter = true, Fire = true, Smoke = true, Sparkles = true, Trail = true, Beam = true, PointLight = true,
	SpotLight = true, SurfaceLight = true, Highlight = true, BillboardGui = true }
local EYES = { EY = true, PU = true, IR = true }
local SMOOTH = { "TopSurface", "BottomSurface", "FrontSurface", "BackSurface", "LeftSurface", "RightSurface" }
local function frost(statue: Model)
	for _, d in statue:GetDescendants() do
		if REMOVE[d.ClassName] then
			d:Destroy()
		end
	end
	local far = false
	for _, d in statue:GetDescendants() do
		if d:IsA("BasePart") and d:GetAttribute("Set") == "Far" then
			far = true
			break
		end
	end
	for _, d in statue:GetDescendants() do
		if d:IsA("BasePart") and far then
			local set = d:GetAttribute("Set")
			local eye = set == "Glow" and d:GetAttribute("GlowKey") == "Eye"
			if set == "Far" or eye then
				d.Transparency = 0
				if eye then
					d.Name = "EY"
				end
			elseif set then
				d:Destroy()
				continue
			end
		end
		if d:IsA("BasePart") then
			if d.Transparency >= 1 and d ~= statue.PrimaryPart then
				d:Destroy()
				continue
			end
			d.Anchored = true
			d.CanCollide, d.CanQuery, d.CanTouch = false, false, false
			d.Material = Enum.Material.Ice
			d.Color = if EYES[d.Name] then SETTINGS.Eyes else SETTINGS.Ice
			d.Reflectance = 0.05
			if d:IsA("MeshPart") then
				d.TextureID = ""
			else
				for _, face in SMOOTH do
					d[face] = Enum.SurfaceType.Smooth
				end
			end
		end
	end
	statue.Name = "Statue"
end

-- The frozen statue of a creature (one carving per creature: every pedestal with it shares the meshes).
local function statueOf(creatureId: string): Model?
	if carved[creatureId] == nil then
		-- (the normal look: Strip keeps a mesh pet's far version and glow for it, which frost carves from)
		local ok, built = pcall(PetLooks.Build, creatureId, CFrame.identity, "Normal", { Strip = true })
		if ok and built then
			frost(built)
			-- sized to the pedestal: Statue.Height tall at most, Statue.Width across at most
			local _, size = built:GetBoundingBox()
			local fit = math.min(SETTINGS.Statue.Height / size.Y, SETTINGS.Statue.Width / math.max(size.X, size.Z))
			built:ScaleTo(built:GetScale() * fit)
			carved[creatureId] = built
		else
			warn(`[World] Hall of Fame: no statue for {creatureId}: {built}`)
			carved[creatureId] = false
		end
	end
	local statue = carved[creatureId]
	return if statue then statue:Clone() else nil
end

local function plate(pedestal: BasePart, title: string, name: string, value: string?)
	local old = pedestal:FindFirstChild("Plate")
	if old then
		old:Destroy()
	end
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Plate"
	gui.Face = Enum.NormalId.Front
	gui.CanvasSize = Vector2.new(300, 300 * pedestal.Size.Y / pedestal.Size.X)
	gui.LightInfluence = 0
	gui.MaxDistance = 90
	gui.Parent = pedestal
	local function line(text: string, y: number, height: number, color: Color3)
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Position = UDim2.fromScale(0.05, y)
		label.Size = UDim2.fromScale(0.9, height)
		label.Font = Enum.Font.FredokaOne
		label.TextScaled = true
		label.TextColor3 = color
		label.TextStrokeTransparency = 0
		label.TextStrokeColor3 = Color3.fromRGB(20, 40, 70)
		label.Text = text
		label.Parent = gui
	end
	line(string.upper(title), 0.06, 0.26, SETTINGS.Plate.Title)
	line(name, 0.36, 0.34, SETTINGS.Plate.Name)
	if value then
		line(value, 0.72, 0.22, Color3.fromRGB(190, 230, 255))
	end
end

local function pedestalOf(i: number): (Model, BasePart)
	assert(model, "the Hall of Fame isn't built")
	local holder = model:FindFirstChild("Statue" .. i) :: Model
	return holder, holder:FindFirstChild("Pedestal") :: BasePart
end

local function crystal(holder: Model, top: CFrame)
	local model = Instance.new("Model")
	model.Name = "Crystal"
	for k, shard in { { 1.4, 4.4, 0, 0 }, { 1, 3, 0.9, 28 }, { 0.9, 2.6, -0.9, -30 } } do
		WorldShapes.Part(model, "Shard" .. k, Vector3.new(shard[1], shard[2], shard[1]),
			top * CFrame.new(shard[3], shard[2] / 2 - 0.2, 0) * CFrame.Angles(0, math.rad(40 * k), math.rad(shard[4])), SETTINGS.Ice, Enum.Material.Ice)
	end
	model.Parent = holder
end

local function setStatue(i: number, player: Player?, value: number, creatureId: string?)
	local holder, pedestal = pedestalOf(i)
	local board = BOARDS[i]
	for _, child in holder:GetChildren() do
		if child.Name == "Statue" or child.Name == "Crystal" then
			child:Destroy()
		end
	end
	local top = spotOf(i) * CFrame.new(0, SETTINGS.Pedestal.Size.Y + SETTINGS.Pedestal.Cap, 0)
	local statue = creatureId and statueOf(creatureId)
	if statue then
		-- standing on the pedestal, facing the plaza: its pivot moved so the bottom of its box is on the top
		statue:PivotTo(top)
		local box, size = statue:GetBoundingBox()
		local bottom = box.Position.Y - size.Y / 2
		statue:PivotTo(top + Vector3.new(0, top.Position.Y - bottom, 0))
		statue.Parent = holder
	else
		crystal(holder, top)
	end
	if player then
		plate(pedestal, board.Title, player.DisplayName, NumberFormat.Short(value))
	else
		plate(pedestal, board.Title, "Be the first!", nil)
	end
end

local function buildPedestals(root: Folder)
	local hall = Instance.new("Model")
	hall.Name = "HallOfFame"
	hall.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local size = SETTINGS.Pedestal.Size
	for i = 1, math.min(#BOARDS, #SETTINGS.Statues) do
		local holder = Instance.new("Model")
		holder.Name = "Statue" .. i
		local ground = spotOf(i)
		WorldShapes.Part(holder, "Step", Vector3.new(size.X + 1.2, 0.5, size.Z + 1.2), ground * CFrame.new(0, 0.25, 0), SETTINGS.Stone, Enum.Material.Slate, true)
		local pedestal = WorldShapes.Part(holder, "Pedestal", size, ground * CFrame.new(0, size.Y / 2 + 0.3, 0), SETTINGS.Ice, Enum.Material.Ice, true)
		pedestal.Transparency = 0.05
		WorldShapes.Part(holder, "Cap", Vector3.new(size.X + 0.5, SETTINGS.Pedestal.Cap, size.Z + 0.5), ground * CFrame.new(0, size.Y + SETTINGS.Pedestal.Cap / 2, 0), WorldShapes.Snow, Enum.Material.Snow, true)
		holder.Parent = hall
	end
	hall.Parent = root
	model = hall
end

function HallOfFame.Refresh()
	if not model then
		return
	end
	for i, board in BOARDS do
		if i > #SETTINGS.Statues then
			break
		end
		local entries = {}
		local byId = {}
		local pets = {} -- [user id] = their best pet's creature id
		for _, player in Players:GetPlayers() do
			local data = PlayerData.IsReady(player) and PlayerData.Get(player)
			if data then
				local value = tonumber(data[board.Field]) or 0
				table.insert(entries, { UserId = player.UserId, Value = value, Joined = joined[player] or math.huge })
				byId[player.UserId] = player
				pets[player.UserId] = WorldDressingRules.StatuePet(data.Pets)
			end
		end
		local top = WorldDressingRules.TopEntry(entries)
		local userId = if top then top.UserId else 0
		local text = if top then NumberFormat.Short(top.Value) else ""
		local pet = if top then pets[top.UserId] else nil
		local now = shown[i]
		if not now or now.UserId ~= userId or now.Pet ~= pet then
			shown[i] = { UserId = userId, Text = text, Pet = pet }
			setStatue(i, top and byId[top.UserId], if top then top.Value else 0, pet)
		elseif now.Text ~= text and top then
			now.Text = text
			local _, pedestal = pedestalOf(i)
			plate(pedestal, board.Title, byId[top.UserId].DisplayName, text)
		end
	end
end

-- Who stands on each pedestal now (the debug menu).
function HallOfFame.Shown(): { string }
	local lines = {}
	for i, board in BOARDS do
		local entry = shown[i]
		local player = entry and Players:GetPlayerByUserId(entry.UserId)
		table.insert(lines, `{board.Id}: {if player then player.DisplayName .. " (" .. entry.Text .. "), their " .. tostring(entry.Pet or "no pet yet") else "nobody yet"}`)
	end
	return lines
end

function HallOfFame.Start(root: Folder)
	buildPedestals(root)
	local function join(player: Player)
		joinCount += 1
		joined[player] = joinCount
	end
	Players.PlayerAdded:Connect(join)
	for _, player in Players:GetPlayers() do
		join(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		joined[player] = nil
		task.delay(1, HallOfFame.Refresh) -- (gone: the next best takes the pedestal)
	end)
	task.spawn(function()
		-- (the giants' templates: PetService copies them to ReplicatedStorage at start; without them a giant's statue
		-- would be its old part-built stand-in)
		ReplicatedStorage:WaitForChild("PetTemplates", 10)
		while true do
			local ok, err = pcall(HallOfFame.Refresh)
			if not ok then
				warn("[World] Hall of Fame: " .. tostring(err))
			end
			task.wait(SETTINGS.RefreshSeconds)
		end
	end)
end

return HallOfFame
