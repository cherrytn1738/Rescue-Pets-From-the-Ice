--[[
export_avatar_parts.luau (Studio, EDIT mode, from MCP): the default bacon-hair avatar as the game shows it, for a Blender
render (store-assets/launch/thumb_parts/stage_free_me.py): Roblox's own catalog items (the Man body, Pal Hair, the Blue
and Black Motorcycle Shirt, Dark Green Jeans: AVATAR_ITEMS, as in stage_titan_player.py) built with
Players:CreateHumanoidModelFromDescription, and the game's Santa hat (PlayerHats.Dress). Each call returns JSON for some
of its parts (ONLY: a list of part names, or nil for the list of parts only):
  { Parts = { { Name, Class, Size, CFrame (12 numbers), Colour, Material, Mesh = { V = {x,y,z,...}, F = {a,b,c,...} }?,
    MeshError?, Attachments = { [name] = 12 numbers } } } }
Mesh vertices are in the part's own space at its size (EditableMesh: AssetService:CreateEditableMeshAsync); a part whose
mesh Roblox won't open gives MeshError and its Size (a box stands in). Nothing stays behind: the rig is built in
nil and destroyed.
]]
local ONLY = ONLY_OVERRIDE -- e.g. { "Head", "UpperTorso" }; nil: the parts' names
local Players = game:GetService("Players")
local AssetService = game:GetService("AssetService")
local HttpService = game:GetService("HttpService")

local ITEMS = {
	Head = 86498048, Torso = 86500008, RightArm = 86500036, LeftArm = 86500054, LeftLeg = 86500064, RightLeg = 86500078,
	HairAccessory = 63690008, Shirt = 144076358, Pants = 144076760,
}
local SKIN = Color3.fromRGB(234, 184, 146)

local desc = Instance.new("HumanoidDescription")
for key, id in ITEMS do
	if key == "HairAccessory" then desc.HairAccessory = tostring(id) else desc[key] = id end
end
desc.Face = 0
for _, key in { "HeadColor", "TorsoColor", "LeftArmColor", "RightArmColor", "LeftLegColor", "RightLegColor" } do
	desc[key] = SKIN
end
local rig = Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
rig:PivotTo(CFrame.new(0, 100, 0))
rig.Parent = workspace -- (PlayerHats sizes the hat from the head's attachments)
local ok, err = pcall(function()
	require(game.ServerScriptService.PlayerHats).Dress(rig, true)
end)

local function cf(c: CFrame)
	local out = { c:GetComponents() }
	for i, v in out do out[i] = math.floor(v * 1000 + 0.5) / 1000 end
	return out
end

local function meshOf(part: MeshPart)
	local content = part.MeshContent
	local em = AssetService:CreateEditableMeshAsync(content)
	local verts, ids = {}, {}
	-- the mesh's own space to the part's: scaled to the part's size
	local lo, hi = Vector3.new(math.huge, math.huge, math.huge), Vector3.new(-math.huge, -math.huge, -math.huge)
	local list = em:GetVertices()
	for _, id in list do
		local p = em:GetPosition(id)
		lo, hi = lo:Min(p), hi:Max(p)
	end
	local extent = hi - lo
	local scale = Vector3.new(part.Size.X / math.max(extent.X, 1e-4), part.Size.Y / math.max(extent.Y, 1e-4), part.Size.Z / math.max(extent.Z, 1e-4))
	local centre = (lo + hi) / 2
	for i, id in list do
		ids[id] = i - 1
		local p = (em:GetPosition(id) - centre) * scale
		table.insert(verts, math.floor(p.X * 1000 + 0.5) / 1000)
		table.insert(verts, math.floor(p.Y * 1000 + 0.5) / 1000)
		table.insert(verts, math.floor(p.Z * 1000 + 0.5) / 1000)
	end
	local faces = {}
	for _, face in em:GetFaces() do
		for _, v in em:GetFaceVertices(face) do
			table.insert(faces, ids[v])
		end
	end
	em:Destroy()
	return { V = verts, F = faces }
end

local parts = {}
for _, d in rig:GetDescendants() do
	if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" and d.Transparency < 1 then
		table.insert(parts, d)
	end
end
local out = { Parts = {}, Hat = ok and "dressed" or tostring(err) }
for _, part in parts do
	local name = part.Name
	if part.Parent and part.Parent:IsA("Accessory") then
		name = part.Parent.Name .. "/" .. part.Name
	end
	if ONLY == nil then
		table.insert(out.Parts, { Name = name, Class = part.ClassName, Size = { part.Size.X, part.Size.Y, part.Size.Z } })
	elseif table.find(ONLY, name) then
		local entry = {
			Name = name, Class = part.ClassName, Size = { part.Size.X, part.Size.Y, part.Size.Z }, CFrame = cf(part.CFrame - Vector3.new(0, 100, 0)),
			Colour = { math.floor(part.Color.R * 255), math.floor(part.Color.G * 255), math.floor(part.Color.B * 255) },
			Material = part.Material.Name, Attachments = {},
		}
		if part:IsA("MeshPart") then
			local fine, result = pcall(meshOf, part)
			if fine then entry.Mesh = result else entry.MeshError = tostring(result) end
		elseif part:FindFirstChildOfClass("SpecialMesh") then
			local m = part:FindFirstChildOfClass("SpecialMesh")
			entry.Special = { MeshType = m.MeshType.Name, Scale = { m.Scale.X, m.Scale.Y, m.Scale.Z }, MeshId = m.MeshId }
		end
		for _, a in part:GetChildren() do
			if a:IsA("Attachment") then entry.Attachments[a.Name] = cf(a.CFrame) end
		end
		table.insert(out.Parts, entry)
	end
end
-- the clothes: their template pictures (for colours)
local shirt, pants = rig:FindFirstChildOfClass("Shirt"), rig:FindFirstChildOfClass("Pants")
out.Shirt = shirt and shirt.ShirtTemplate or nil
out.Pants = pants and pants.PantsTemplate or nil
rig:Destroy()
return HttpService:JSONEncode(out)
