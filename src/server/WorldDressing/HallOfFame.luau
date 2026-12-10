--[[
HallOfFame (server, WorldDressingService): ice statues of this server's top players in the plaza
(WorldDressingConfig.HallOfFame; docs/GAME_DESIGN.md, "World dressing"). One pedestal per leaderboard
(GameConfig.Leaderboards.Boards, in order), in the gap between the paths to plots 1 and 2, facing the plaza's centre.
Every RefreshSeconds each board's top player here is the one with the most of its Field in their save
(WorldDressingRules.TopEntry: ties go to whoever joined first); when that changes the statue is rebuilt: their avatar
as an R6 rig (their HumanoidDescription, from Roblox or their character; their character as it is if neither comes)
frozen into frosted ice, Scale times their size. R6 on purpose: its body is plain parts, drawn together, where an R15
body is 15 meshes of its own (the three statues were 95 draw calls and 32k triangles from the plaza's rim). The pedestal's plate shows the board's title, their name and the value. With nobody above 0: a frosted crystal
and "Be the first!". Workspace.WorldDressing.HallOfFame, an Atomic model (it streams in whole).
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.GameConfig)
local NumberFormat = require(ReplicatedStorage.NumberFormat)
local WorldDressingConfig = require(ReplicatedStorage.WorldDressingConfig)
local WorldDressingRules = require(ReplicatedStorage.WorldDressingRules)
local WorldShapes = require(ReplicatedStorage.WorldShapes)
local PlayerData = require(script.Parent.Parent.PlayerData)

local HallOfFame = {}

local SETTINGS = WorldDressingConfig.HallOfFame
local BOARDS = GameConfig.Leaderboards.Boards
local model: Model? = nil
local joined = {} -- [player] = order they joined in
local joinCount = 0
local shown = {} -- [board index] = { UserId, Text }
local avatars = {} -- [user id] = a frozen statue to clone (one fetch per player)

-- Where statue i stands: its ground frame, facing the plaza's centre.
local function spotOf(i: number): CFrame
	local spot = SETTINGS.Statues[i]
	local x, z = WorldDressingRules.PlazaPoint(spot.Degrees, spot.Radius)
	local position = Vector3.new(x, WorldShapes.PlazaTop, z)
	return CFrame.lookAt(position, Vector3.new(0, WorldShapes.PlazaTop, 0))
end

-- Turns an avatar into frosted ice: every part anchored and see-through ice blue, textures and clothes gone, the face
-- kept faintly (a frosted carving), nothing that moves, sounds or scripts.
local REMOVE = { Shirt = true, Pants = true, ShirtGraphic = true, SurfaceAppearance = true, Script = true, LocalScript = true,
	Sound = true, ParticleEmitter = true, Fire = true, Smoke = true, Sparkles = true, Trail = true, Beam = true,
	PointLight = true, SpotLight = true, SurfaceLight = true, ForceField = true, BillboardGui = true }
local function frost(avatar: Model)
	for _, d in avatar:GetDescendants() do
		if REMOVE[d.ClassName] then
			d:Destroy()
		end
	end
	-- an accessory's handle onto the body by its weld (a model built from a description, out of the Workspace, has the
	-- welds but its handles where they were made: anchored as they are, they'd float hundreds of studs away)
	for _, weld in avatar:GetDescendants() do
		if weld:IsA("Weld") and weld.Part0 and weld.Part1 then
			if weld.Part0.Parent and weld.Part0.Parent:IsA("Accessory") then
				weld.Part0.CFrame = weld.Part1.CFrame * weld.C1 * weld.C0:Inverse()
			elseif weld.Part1.Parent and weld.Part1.Parent:IsA("Accessory") then
				weld.Part1.CFrame = weld.Part0.CFrame * weld.C0 * weld.C1:Inverse()
			end
		end
	end
	for _, d in avatar:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide, d.CanQuery, d.CanTouch = false, false, false
			d.Material = Enum.Material.Glass
			d.Color = SETTINGS.Ice
			d.Transparency = if d.Name == "HumanoidRootPart" then 1 else SETTINGS.IceTransparency
			d.Reflectance = 0.08
			if d:IsA("MeshPart") then
				d.TextureID = ""
			end
		elseif d:IsA("SpecialMesh") then
			d.TextureId = ""
			d.VertexColor = Vector3.new(SETTINGS.Ice.R, SETTINGS.Ice.G, SETTINGS.Ice.B)
		elseif d:IsA("Decal") then
			d.Color3 = Color3.fromRGB(70, 110, 160) -- (the face: a frosted carving)
			d.Transparency = 0.35
		end
	end
	local humanoid = avatar:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		humanoid:Destroy() -- (every part is anchored: the statue holds its shape)
	end
	avatar.Name = "Statue"
end

local function avatarOf(player: Player): Model?
	local userId = player.UserId
	if avatars[userId] then
		return avatars[userId]:Clone()
	end
	-- their avatar's description: from Roblox, else the one their character wears (Studio's test players)
	local description = nil
	local found, fromRoblox = pcall(Players.GetHumanoidDescriptionFromUserIdAsync, Players, userId)
	if found then
		description = fromRoblox
	else
		local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		local applied, worn = false, nil
		if humanoid then
			applied, worn = pcall(humanoid.GetAppliedDescription, humanoid)
		end
		description = if applied then worn else nil
	end
	local avatar = nil
	if description then
		local made, model = pcall(Players.CreateHumanoidModelFromDescriptionAsync, Players, description, Enum.HumanoidRigType.R6)
		avatar = if made then model else nil
	end
	if not avatar then
		-- (a failed request: their character as it is)
		local character = player.Character
		if not character then
			return nil
		end
		local archivable = character.Archivable
		character.Archivable = true
		avatar = character:Clone()
		character.Archivable = archivable
	end
	if not avatar then
		return nil
	end
	frost(avatar)
	avatars[userId] = avatar
	return avatar:Clone()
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

local function setStatue(i: number, player: Player?, value: number)
	local holder, pedestal = pedestalOf(i)
	local board = BOARDS[i]
	for _, child in holder:GetChildren() do
		if child.Name == "Statue" or child.Name == "Crystal" then
			child:Destroy()
		end
	end
	local top = spotOf(i) * CFrame.new(0, SETTINGS.Pedestal.Size.Y + SETTINGS.Pedestal.Cap, 0)
	local avatar = player and avatarOf(player)
	if player and avatar then
		avatar:ScaleTo(avatar:GetScale() * SETTINGS.Scale)
		-- feet on the pedestal: the avatar's pivot (its root) at the right height over the bottom of its box
		avatar:PivotTo(top)
		local box, size = avatar:GetBoundingBox()
		local bottom = box.Position.Y - size.Y / 2
		avatar:PivotTo(top + Vector3.new(0, top.Position.Y - bottom, 0))
		avatar.Parent = holder
		plate(pedestal, board.Title, player.DisplayName, NumberFormat.Short(value))
	else
		local crystal = Instance.new("Model")
		crystal.Name = "Crystal"
		for k, shard in { { 1.4, 4.4, 0, 0 }, { 1, 3, 0.9, 28 }, { 0.9, 2.6, -0.9, -30 } } do
			local p = WorldShapes.Part(crystal, "Shard" .. k, Vector3.new(shard[1], shard[2], shard[1]),
				top * CFrame.new(shard[3], shard[2] / 2 - 0.2, 0) * CFrame.Angles(0, math.rad(40 * k), math.rad(shard[4])), SETTINGS.Ice, Enum.Material.Glass)
			p.Transparency = 0.15
		end
		crystal.Parent = holder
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
		for _, player in Players:GetPlayers() do
			local data = PlayerData.IsReady(player) and PlayerData.Get(player)
			if data then
				local value = tonumber(data[board.Field]) or 0
				table.insert(entries, { UserId = player.UserId, Value = value, Joined = joined[player] or math.huge })
				byId[player.UserId] = player
			end
		end
		local top = WorldDressingRules.TopEntry(entries)
		local userId = if top then top.UserId else 0
		local text = if top then NumberFormat.Short(top.Value) else ""
		local now = shown[i]
		if not now or now.UserId ~= userId then
			shown[i] = { UserId = userId, Text = text }
			setStatue(i, top and byId[top.UserId], if top then top.Value else 0)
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
		table.insert(lines, `{board.Id}: {if player then player.DisplayName .. " (" .. entry.Text .. ")" else "nobody yet"}`)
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
		avatars[player.UserId] = nil
		task.delay(1, HallOfFame.Refresh) -- (gone: the next best takes the pedestal)
	end)
	task.spawn(function()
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
