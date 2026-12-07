--[[
StageKit: the THUMBNAIL STAGE's own code (tools/thumbnail_stage/README.md). It lives only in the stage place
(ServerStorage.ThumbnailStage.StageKit, built from this file by build_stage.py), never in the game. The stage's
"Thumbnail Stage" plugin calls it for every button; build_stage.py calls StageKit.Build(step) to lay the stage out.

Everything is the game's own: PetLooks + PetVariants (the pets as they follow you, and their real variant looks),
IceBlockLook + the ice kit (the real block look), PlayerHats (the Santa hat), the tool templates with their family's
grip (SwingConfig), LightingConfig's looks. The game's modules are copies in ReplicatedStorage and
ServerStorage.ThumbnailStage.Game (EventService is a stand-in: no DataStore is ever touched).

Workspace.ThumbnailStage:
  Set     the snowy ground's pines round the open set at the origin (terrain: the ground, hills and mountains)
  Shelf   the props shelf's signs and name plates (off to one side, behind the set's camera)
  Props   everything you drag into a scene; each has StageKind, StageId and StageHome (its place on the shelf)
  Lights  the Studio look's lights;  Aurora  the Aurora night look's northern lights
]]
local AssetService = game:GetService("AssetService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local HOME = ServerStorage:WaitForChild("ThumbnailStage")
local GAME = HOME:WaitForChild("Game")
local TEMPLATES = HOME:WaitForChild("Templates") -- (the game's templates, copied in by build_stage.py)

-- The game's modules find these in ReplicatedStorage (PetLooks the giants, IceBlockLook the ice kit and the Present
-- Block's bow). ReplicatedStorage is managed by the game's Rojo project, so if Rojo is ever connected to the stage it
-- removes them: the masters stay in ServerStorage (not Rojo's) and the copies are put back whenever they're missing.
local SHARED = { "PetTemplates", "IceTemplates", "ChristmasTemplates" }
local function ensureTemplates()
	for _, name in SHARED do
		if not ReplicatedStorage:FindFirstChild(name) and TEMPLATES:FindFirstChild(name) then
			TEMPLATES[name]:Clone().Parent = ReplicatedStorage
		end
	end
end
ensureTemplates()

local CreatureConfig = require(ReplicatedStorage.CreatureConfig)
local IceLooks = require(ReplicatedStorage.IceLooks)
local LayerConfig = require(ReplicatedStorage.LayerConfig)
local LightingConfig = require(ReplicatedStorage.LightingConfig)
local PetLooks = require(ReplicatedStorage.Pets.PetLooks)
local SwingConfig = require(ReplicatedStorage.SwingConfig)
local UpgradeConfig = require(ReplicatedStorage.UpgradeConfig)
local VariantConfig = require(ReplicatedStorage.VariantConfig)
local PetVariants = require(GAME.PetVariants)

local StageKit = {}

-- Roblox's own free catalog items for the default "bacon hair" avatar (creator Roblox; the same as the Titan
-- thumbnail's, store-assets/launch/thumb_parts/stage_titan_player.py)
StageKit.AvatarItems = {
	Head = 86498048, -- Man Head (the classic one)
	Torso = 86500008, RightArm = 86500036, LeftArm = 86500054, LeftLeg = 86500064, RightLeg = 86500078, -- the Man bundle
	HairAccessory = 63690008, -- Pal Hair
	Shirt = 144076358, -- Blue and Black Motorcycle Shirt
	Pants = 144076760, -- Dark Green Jeans
}
StageKit.Skin = Color3.fromRGB(234, 184, 146)
StageKit.IronPick = "Tool4"

StageKit.Variants = { "Normal", "Frosted", "Crystal", "Aurora", "Prismatic", "Celestial", "Eternal", "AbsoluteZero" }
StageKit.Looks = { "BrightDay", "GoldenSunset", "AuroraNight", "Studio" }
StageKit.IceKinds = { "Clear", "Real", "Shatter" }

-- The poses: each joint's turn in degrees ({ x, y, z } in the joint's frame: x raises a limb forward, z out to the
-- side, a negative elbow/knee x bends it), and how the held tool sits in the hand (Aim, in the avatar's own space:
-- forward is -Z, right +X, up +Y; Shaft: the way the handle runs from the fist to the head; Strike: the way the
-- pick's point faces).
local HANG = { Shaft = { 0.09, -0.46, -0.88 }, Strike = { 0.11, -0.88, 0.47 } } -- head forward and low, point down
StageKit.Poses = {
	Standing = {
		Joints = { LeftShoulder = { 0, 0, -4 }, RightShoulder = { 8, 0, 6 }, RightElbow = { 14, 0, 0 } },
		Aim = HANG,
	},
	PickOnShoulder = {
		Joints = {
			RightShoulder = { 30, 0, 14 }, RightElbow = { 140, 0, 0 },
			LeftShoulder = { 0, 0, -6 }, LeftHip = { 0, 0, -3 }, RightHip = { 0, 0, 3 },
		},
		Aim = { Shaft = { -0.17, 0.38, 0.91 }, Strike = { 0, -1, 0 } }, -- over the shoulder, the head behind the back
	},
	HoldAtSide = {
		Joints = { RightShoulder = { 10, 0, 8 }, RightElbow = { 22, 0, 0 }, LeftShoulder = { 0, 0, -5 } },
		Aim = HANG,
	},
	Swinging = {
		Joints = {
			Waist = { 0, -22, 0 }, RightShoulder = { 170, 0, 18 }, RightElbow = { 40, 0, 0 },
			LeftShoulder = { 40, 0, -20 }, LeftElbow = { 50, 0, 0 },
			LeftHip = { 22, 0, -6 }, LeftKnee = { -18, 0, 0 }, RightHip = { -14, 0, 6 }, RightKnee = { -8, 0, 0 },
		},
		Aim = { Shaft = { 0, 0.55, 0.85 }, Strike = { 0, 1, 0 } }, -- wound up over the head
	},
	Cheering = {
		Joints = {
			LeftShoulder = { 10, 0, -165 }, LeftElbow = { 10, 0, 0 }, RightShoulder = { 10, 0, 165 }, RightElbow = { 10, 0, 0 },
			LeftHip = { 0, 0, -9 }, RightHip = { 0, 0, 9 },
		},
		Aim = { Shaft = { 0.3, 0.95, 0 }, Strike = { 1, 0, 0 } }, -- raised high
	},
	Pointing = {
		Joints = {
			LeftShoulder = { 88, 0, -18 }, LeftElbow = { 4, 0, 0 }, Waist = { 0, 12, 0 },
			RightShoulder = { 6, 0, 8 }, RightElbow = { 18, 0, 0 },
		},
		Aim = HANG,
	},
	Shocked = {
		Joints = {
			LeftShoulder = { 55, 0, -35 }, LeftElbow = { 70, 0, 0 }, RightShoulder = { 55, 0, 35 }, RightElbow = { 70, 0, 0 },
			Waist = { -8, 0, 0 }, LeftHip = { 0, 0, -6 }, RightHip = { 0, 0, 6 },
		},
		Aim = { Shaft = { 0.3, -0.55, -0.78 }, Strike = { 0, -1, 0 } },
	},
}
StageKit.PoseOrder = { "Standing", "PickOnShoulder", "HoldAtSide", "Swinging", "Cheering", "Pointing", "Shocked", "LookBack" }

---------------------------------------------------------------------------------------------------------------------
-- folders, props
---------------------------------------------------------------------------------------------------------------------

local function folder(parent: Instance, name: string): Folder
	local found = parent:FindFirstChild(name)
	if not found then
		found = Instance.new("Folder")
		found.Name = name
		found.Parent = parent
	end
	return found
end

function StageKit.Root(): Folder
	return folder(Workspace, "ThumbnailStage")
end

local function props(): Folder
	return folder(StageKit.Root(), "Props")
end

local function quiet(part: BasePart, collide: boolean?)
	part.Anchored = true
	part.CanCollide = collide == true
	part.CanTouch = false
end

-- Takes an instance out of the place so Ctrl+Z can put it back: Undo can't bring back a Destroy()ed instance (its
-- Parent is locked), so the buttons' actions never Destroy what was already in the place.
local function remove(instance: Instance)
	instance.Parent = nil
end

local function anchorAll(model: Instance)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
		end
	end
end

-- The stage prop (the model with StageKind) a selected part belongs to.
function StageKit.PropOf(instance: Instance?): Model?
	while instance and instance ~= Workspace do
		if instance:IsA("Model") and instance:GetAttribute("StageKind") then
			return instance
		end
		instance = instance.Parent
	end
	return nil
end

function StageKit.Selected(selection: { Instance }, kind: string?): { Model }
	local found, seen = {}, {}
	for _, item in selection do
		local prop = StageKit.PropOf(item)
		if prop and not seen[prop] and (kind == nil or prop:GetAttribute("StageKind") == kind) then
			seen[prop] = true
			table.insert(found, prop)
		end
	end
	return found
end

local function register(model: Model, kind: string, id: string, label: string)
	model.Name = label
	model:SetAttribute("StageKind", kind)
	model:SetAttribute("StageId", id)
	model:SetAttribute("StageHome", model:GetPivot())
	model:SetAttribute("BuiltScale", model:GetScale())
	model.Parent = props()
end

-- A replacement for a prop (a new pose, variant): the same id, home, name and place.
local function takeOver(old: Model, new: Model)
	for _, key in { "StageKind", "StageId", "StageHome", "BuiltScale", "Default" } do
		if old:GetAttribute(key) ~= nil and new:GetAttribute(key) == nil then
			new:SetAttribute(key, old:GetAttribute(key))
		end
	end
	new.Name = old.Name
	new.Parent = old.Parent
	remove(old)
end

-- The box of a model's visible parts (its pivot's turn), leaving out what `skip` names.
local function visibleBox(model: Model, skip: Instance?): (CFrame, Vector3)
	local frame = model:GetPivot().Rotation
	local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 1 and not (skip and part:IsDescendantOf(skip)) then
			local cf = frame:ToObjectSpace(part.CFrame)
			local s = part.Size / 2
			for _, sx in { -1, 1 } do
				for _, sy in { -1, 1 } do
					for _, sz in { -1, 1 } do
						local p = cf * Vector3.new(sx * s.X, sy * s.Y, sz * s.Z)
						lo, hi = lo:Min(p), hi:Max(p)
					end
				end
			end
		end
	end
	if lo.X == math.huge then
		return model:GetPivot(), Vector3.one
	end
	return frame * CFrame.new((lo + hi) / 2), hi - lo
end
StageKit.VisibleBox = visibleBox

---------------------------------------------------------------------------------------------------------------------
-- labels
---------------------------------------------------------------------------------------------------------------------

local INK = Color3.fromRGB(22, 30, 48)
local function plate(parent: Instance, text: string, at: Vector3, width: number, height: number, colour: Color3?, tilt: number?)
	local part = Instance.new("Part")
	part.Name = "Label"
	part.Size = Vector3.new(width, height, 0.2)
	part.Color = colour or Color3.fromRGB(246, 250, 255)
	part.Material = Enum.Material.SmoothPlastic
	part.CastShadow = false
	quiet(part)
	part.CanQuery = true
	local up = math.rad(tilt or 60)
	part.CFrame = CFrame.lookAt(at, at + Vector3.new(0, math.sin(up), math.cos(up)))
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 60
	gui.LightInfluence = 0
	gui.Parent = part
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = INK
	label.Text = text
	label.Parent = gui
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0.04, 0), UDim.new(0.04, 0)
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0.1, 0), UDim.new(0.1, 0)
	pad.Parent = label
	part.Parent = parent
	return part
end

---------------------------------------------------------------------------------------------------------------------
-- the shelf: rows from the shelf's start along +X, each row further along -Z; the items face +Z (the walkway)
---------------------------------------------------------------------------------------------------------------------

StageKit.ShelfStart = Vector3.new(-160, 0, -80) -- the first row's left end (the set is at the origin, looking +Z)
local GAP = 3
local ROW_GAP = 9

local function shelf(): Folder
	return folder(StageKit.Root(), "Shelf")
end

-- items: { { id, label, build = function(cframe) -> Model } }. Each is built facing +Z, then moved so its box sits on
-- the ground at the row's next spot. Returns the models.
local function row(title: string, items)
	local s = shelf()
	local z = s:GetAttribute("NextZ") or StageKit.ShelfStart.Z
	local x = StageKit.ShelfStart.X
	local built, depth = {}, 4
	local rowFolder = folder(s, title)
	for _, item in items do
		local model = item.build(CFrame.lookAt(Vector3.new(x, 0, z), Vector3.new(x, 0, z + 1)))
		if model then
			model.Parent = props() -- (measured in the Workspace)
			local box, size = visibleBox(model)
			local move = Vector3.new(x + size.X / 2 - box.Position.X, -(box.Position.Y - size.Y / 2), z - size.Z / 2 - box.Position.Z)
			model:PivotTo(model:GetPivot() + move)
			register(model, item.kind, item.id, item.label)
			for key, value in item.attributes or {} do
				model:SetAttribute(key, value)
			end
			local width = math.max(size.X, 4.5)
			plate(rowFolder, item.label, Vector3.new(x + size.X / 2, 0.55, z + 1.6), math.min(width, 9), 1.1)
			x += math.max(size.X, 4.5) + GAP
			depth = math.max(depth, size.Z)
			table.insert(built, model)
		end
		task.wait()
	end
	-- the row's sign at its left end, and a strip of darker snow under it
	local sign = plate(rowFolder, title, Vector3.new(StageKit.ShelfStart.X - 9, 2.2, z - depth / 2 + 1), 14, 3.4, Color3.fromRGB(255, 214, 102), 82)
	sign.Name = "RowSign"
	local base = Instance.new("Part")
	base.Name = "RowFloor"
	base.Size = Vector3.new(x - StageKit.ShelfStart.X + 20, 0.2, depth + 5)
	base.CFrame = CFrame.new((StageKit.ShelfStart.X - 16 + x) / 2, 0.1, z - depth / 2 + 1)
	base.Color = Color3.fromRGB(214, 228, 244)
	base.Material = Enum.Material.SmoothPlastic
	base.CastShadow = false
	quiet(base, true)
	base.Parent = rowFolder
	s:SetAttribute("NextZ", z - depth - ROW_GAP)
	return built
end

---------------------------------------------------------------------------------------------------------------------
-- pets
---------------------------------------------------------------------------------------------------------------------

-- A pet as PetFollow builds it (PetLooks.Build in the variant's build look, stripped; PetVariants.Apply), its
-- particles on and anchored, standing on `cframe` (its feet).
function StageKit.MakePet(creatureId: string, cframe: CFrame, variant: string?): Model?
	variant = variant or "Normal"
	local model = PetLooks.Build(creatureId, cframe, PetVariants.BuildLook(variant), { Strip = true, KeepTwin = PetVariants.KeepsTwin(variant) })
	if not model then
		return nil
	end
	model.Parent = props()
	local handle = PetVariants.Apply(model, creatureId, variant, CreatureConfig.PetSize(creatureId))
	if handle then
		for _, e in handle.emitters do
			e.Enabled = true
			pcall(function()
				e:Emit(4)
			end)
		end
		if handle.light then
			handle.light.Enabled = true
		end
	end
	anchorAll(model)
	-- (feet on the given spot: a pet's pivot is at its feet, but a pose can reach lower)
	local box, size = visibleBox(model)
	local bottom = box.Position.Y - size.Y / 2
	model:PivotTo(model:GetPivot() + Vector3.new(0, cframe.Position.Y - bottom, 0))
	model:SetAttribute("Creature", creatureId)
	model:SetAttribute("Variant", variant)
	return model
end

-- The selected pet in a variant's look (rebuilt in place: its size, ice and spot kept).
function StageKit.SetVariant(pet: Model, variant: string): Model
	local creature = pet:GetAttribute("Creature")
	assert(creature, "not a pet")
	local userScale = pet:GetScale() / (pet:GetAttribute("BuiltScale") or pet:GetScale())
	local ice = pet:GetAttribute("Ice")
	local box, size = visibleBox(pet, pet:FindFirstChild("StageIce"))
	local feet = CFrame.new(box.Position - Vector3.new(0, size.Y / 2, 0)) * pet:GetPivot().Rotation
	local new = StageKit.MakePet(creature, feet, variant)
	assert(new, "couldn't build " .. creature)
	new:SetAttribute("BuiltScale", new:GetScale())
	if math.abs(userScale - 1) > 1e-3 then
		new:ScaleTo(new:GetScale() * userScale)
		local b2, s2 = visibleBox(new)
		new:PivotTo(new:GetPivot() + Vector3.new(0, feet.Position.Y - (b2.Position.Y - s2.Y / 2), 0))
	end
	-- (the shelf's home stays where the shelf put it)
	takeOver(pet, new)
	if ice then
		StageKit.Freeze(new, ice)
	end
	return new
end

---------------------------------------------------------------------------------------------------------------------
-- ice
---------------------------------------------------------------------------------------------------------------------

-- the block types: the six layers, the Mythic Block (bought with Robux) and the Christmas Present Block
StageKit.BlockTypes = {}
for _, layer in LayerConfig.Layers do
	table.insert(StageKit.BlockTypes, { Id = layer.Id, Name = layer.Name, Layer = layer.Number })
end
table.insert(StageKit.BlockTypes, { Id = "MythicBlock", Name = "Mythic Block", Layer = 5, Mythic = true })
table.insert(StageKit.BlockTypes, { Id = "PresentBlock", Name = "Present Block", Layer = 1, Present = true })

local CLEAR_TINT = { -- the clear version's faint tint, by block type
	FreshSnow = Color3.fromRGB(218, 240, 255), BlueIce = Color3.fromRGB(180, 226, 255), AncientIce = Color3.fromRGB(150, 196, 255),
	CrystalIce = Color3.fromRGB(175, 245, 255), PrimordialIce = Color3.fromRGB(150, 236, 220), FrozenCore = Color3.fromRGB(150, 175, 235),
	MythicBlock = Color3.fromRGB(225, 190, 255), PresentBlock = Color3.fromRGB(218, 240, 255),
}
local CRACK = Color3.fromRGB(110, 240, 255)

local function blockType(id: string)
	for _, t in StageKit.BlockTypes do
		if t.Id == id then
			return t
		end
	end
	return StageKit.BlockTypes[1]
end

local function kit(): Model
	return TEMPLATES.IceTemplates.Kit
end

local function atlasFor(t)
	return IceLooks.Textures[IceLooks.LayerLooks[t.Layer].Atlas] or ""
end

-- the Present Block's ribbons and bow round a block (the clear and burst versions; the real look has its own)
local RIBBON = Color3.fromRGB(206, 26, 42)
local function ribbons(model: Model, blockCF: CFrame, w: number, h: number)
	local function band(size: Vector3, offset: CFrame)
		local part = Instance.new("Part")
		part.Name = "Ribbon"
		part.Size, part.Color, part.Material, part.CastShadow = size, RIBBON, Enum.Material.SmoothPlastic, false
		quiet(part)
		part.CFrame = blockCF * offset
		part.Parent = model
	end
	local t, b = 0.22, w * 0.15
	band(Vector3.new(w + 0.3, t, b), CFrame.new(0, h / 2 + 0.05, 0))
	band(Vector3.new(b, t, w + 0.3), CFrame.new(w * 0.34, h / 2 + 0.06, 0))
	for _, side in { -1, 1 } do
		band(Vector3.new(t, h, b), CFrame.new(side * (w / 2 + 0.12), 0, 0))
		band(Vector3.new(b, h, t), CFrame.new(w * 0.34, 0, side * (w / 2 + 0.12)))
	end
	local bow = TEMPLATES.ChristmasTemplates:FindFirstChild("PresentBow")
	if bow then
		local copy = bow:Clone()
		local _, size = copy:GetBoundingBox()
		copy:ScaleTo(copy:GetScale() * (w * 0.6 / math.max(size.X, size.Z)))
		local _, s2 = copy:GetBoundingBox()
		copy:PivotTo(blockCF * CFrame.new(w * 0.34, h / 2 + s2.Y * 0.35, 0))
		anchorAll(copy)
		for _, p in copy:GetDescendants() do
			if p:IsA("BasePart") then
				p.Parent = model
			end
		end
		copy:Destroy()
	end
end

-- The clear version: a solid-reading block of clear ice round the pet. A plain glass box (the kit's rounded shell made
-- its edges look uneven through the glass), twelve frost bars of one thickness centred on its edges, a frosted top
-- face and a faint tinted inner volume, so it reads as a block from any angle and the pet stays clearly visible. No
-- crack lines: on clear ice the kit's glowing cracks read as stray streaks across the pet (the real look keeps them).
local function clearIce(model: Model, t, blockCF: CFrame, w: number, h: number)
	local tint = CLEAR_TINT[t.Id] or CLEAR_TINT.FreshSnow
	local fw = 0.3 * h / 7.8 -- the frost edge's thickness, the same on every edge
	local function box(name: string, size: Vector3, cf: CFrame, material: Enum.Material, colour: Color3, transparency: number)
		local part = Instance.new("Part")
		part.Name = name
		part.Size = size
		part.CFrame = cf
		part.Material = material
		part.Color = colour
		part.Transparency = transparency
		part.CastShadow = false
		quiet(part)
		part.Parent = model
		return part
	end
	-- the glass, and inside it a faint tint (a hair smaller, so their faces never fight)
	box("IceShell", Vector3.new(w, h, w), blockCF, Enum.Material.Glass, tint, 0.6)
	box("IceTint", Vector3.new(w, h, w) - Vector3.one * fw * 1.2, blockCF, Enum.Material.SmoothPlastic,
		tint:Lerp(Color3.fromRGB(90, 170, 255), 0.45), 0.86)
	-- the top face: frosted, just over the glass, inside the edge bars
	box("IceTop", Vector3.new(w - fw, 0.06 * h / 7.8, w - fw), blockCF * CFrame.new(0, h / 2 + 0.01, 0), Enum.Material.SmoothPlastic,
		Color3.fromRGB(232, 248, 255), 0.3)
	-- the twelve edges, each centred on the box's edge line
	local hw, hh = w / 2, h / 2
	local function strip(a: Vector3, b: Vector3)
		local pa, pb = blockCF * a, blockCF * b
		local part = box("Frost", Vector3.new(fw, fw, (pb - pa).Magnitude + fw), CFrame.lookAt((pa + pb) / 2, pb),
			Enum.Material.SmoothPlastic, Color3.fromRGB(236, 250, 255), 0.15)
		return part
	end
	for _, sy in { -1, 1 } do
		for _, sz in { -1, 1 } do
			strip(Vector3.new(-hw, sy * hh, sz * hw), Vector3.new(hw, sy * hh, sz * hw))
		end
	end
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			strip(Vector3.new(sx * hw, -hh, sz * hw), Vector3.new(sx * hw, hh, sz * hw))
		end
	end
	for _, sx in { -1, 1 } do
		for _, sy in { -1, 1 } do
			strip(Vector3.new(sx * hw, sy * hh, -hw), Vector3.new(sx * hw, sy * hh, hw))
		end
	end
	local k = kit()
	if t.Present then
		ribbons(model, blockCF, w, h)
	end
	if t.Mythic then
		for _, name in { "IceMythicGlass", "IceMythicGlow" } do
			local template = k:FindFirstChild(name)
			if template then
				local scale = h / IceLooks.TemplateHeight
				local c = template:Clone()
				c.Size = template.Size * scale
				c.CFrame = blockCF * CFrame.new(0, -h / 2, 0) * CFrame.new(template.Position * scale) * template.CFrame.Rotation
				if c.TextureID ~= "" then
					c.TextureID = atlasFor(t)
				end
				quiet(c)
				c.Parent = model
			end
		end
	end
end

-- The real look: the game's own IceBlockLook.Build over an invisible block part (as IceBlocks draws a block), its
-- glow and aura aimed at the camera as it is now (press the button again after moving the camera far round).
local function realIce(model: Model, t, blockCF: CFrame, w: number, h: number, rarity: string)
	local IceBlockLook = require(GAME.IceBlockLook)
	local block = Instance.new("Part")
	block.Name = "BlockCore"
	block.Size = Vector3.new(w, h, w)
	block.CFrame = blockCF
	block.Transparency = 1
	block.CastShadow = false
	quiet(block)
	block.CanQuery = false
	block.Parent = model
	local core = Instance.new("Attachment")
	core.Name = "Core"
	core.Parent = block
	local glow = Instance.new("PointLight")
	glow.Name = "Glow"
	glow.Enabled = false
	glow.Parent = core
	local view = { folder = model, block = block, core = block, glow = glow }
	IceBlockLook.Build(view, h, t.Layer, rarity, 1, t.Mythic == true, t.Present == true)
	local look = view.look
	look.ruleAt = math.huge -- (the effect rules need a player: the stage shows every particle at full rate)
	IceBlockLook.Update(view, true, 0, os.clock(), 0)
	local info = IceLooks.Glow and IceLooks.Glow[rarity]
	if info then
		glow.Enabled = true
		glow.Color, glow.Brightness, glow.Range = info.Color, info.Brightness * IceLooks.New.LightScale, info.Range * 0.7
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
		end
	end
end

-- The burst: the kit's own pre-cut pieces (the layer's atlas, solid like flung pieces) flying out from the block,
-- held mid-air, with ice chips; a Mythic Block adds rainbow neon cubes, a Present Block red ribbon pieces.
local function shatterIce(model: Model, t, blockCF: CFrame, w: number, h: number, seed: number)
	local k = kit()
	local rng = Random.new(seed)
	local scale = h / IceLooks.TemplateHeight
	local pivot = blockCF * CFrame.new(0, -h / 2, 0)
	local atlas = atlasFor(t)
	for _, template in k:GetChildren() do
		if template:IsA("BasePart") and template.Name:match("^IcePiece") then
			local part = template:Clone()
			part.Size = template.Size * scale * 0.94
			part.Transparency = 0
			if part.TextureID ~= "" then
				part.TextureID = atlas
			end
			local home = pivot * CFrame.new(template.Position * scale) * template.CFrame.Rotation
			local out = blockCF:PointToObjectSpace(home.Position) * Vector3.new(1, 0, 1)
			out = if out.Magnitude > 0.1 then out.Unit else Vector3.xAxis
			local push = w * rng:NextNumber(0.45, 0.85)
			local lift = h * rng:NextNumber(0.05, 0.4)
			local offset = blockCF:VectorToWorldSpace(out * push) + Vector3.new(0, lift, 0)
			part.CFrame = (home + offset) * CFrame.Angles(rng:NextNumber(-0.7, 0.7), rng:NextNumber(-0.7, 0.7), rng:NextNumber(-0.7, 0.7))
			part.CastShadow = false
			quiet(part)
			part.Parent = model
		end
	end
	for i = 1, 26 do
		local special = (t.Mythic or t.Present) and i % 3 == 0
		local part = Instance.new("Part")
		part.Name = "Chip"
		local size = w * (if special then rng:NextNumber(0.04, 0.08) else rng:NextNumber(0.05, 0.13))
		part.Size = if t.Present and special then Vector3.new(size * 0.4, size * 0.8, size * 2.4) else Vector3.one * size
		part.Material = if special and t.Mythic then Enum.Material.Neon elseif special then Enum.Material.SmoothPlastic else Enum.Material.Ice
		part.Color = if special and t.Mythic then Color3.fromHSV(rng:NextNumber(), 0.6, 1)
			elseif special then RIBBON
			else Color3.fromRGB(150 + rng:NextInteger(0, 70), 220 + rng:NextInteger(0, 35), 255)
		local a = rng:NextNumber(0, math.pi * 2)
		local r = w * rng:NextNumber(0.55, 1.25)
		part.CFrame = blockCF * CFrame.new(math.cos(a) * r, h * rng:NextNumber(-0.35, 0.75), math.sin(a) * r)
			* CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), rng:NextNumber(0, 6))
		part.CastShadow = false
		quiet(part)
		part.Parent = model
	end
end

-- An ice model of a block type: kind "Clear", "Real" or "Shatter"; blockCF its middle, h its height (the width
-- follows the game's IceLooks.BlockWidthShare).
function StageKit.MakeIce(kind: string, typeId: string, blockCF: CFrame, h: number, rarity: string?, seed: number?): Model
	local t = blockType(typeId)
	local w = h * IceLooks.BlockWidthShare
	local model = Instance.new("Model")
	model.Name = "StageIce"
	model:SetAttribute("IceKind", kind)
	model:SetAttribute("BlockType", t.Id)
	if kind == "Clear" then
		clearIce(model, t, blockCF, w, h)
	elseif kind == "Real" then
		model.Parent = props() -- (IceBlockLook needs the Workspace's camera; parented properly by the caller)
		realIce(model, t, blockCF, w, h, rarity or (if t.Mythic then "Mythic" else "Common"))
	else
		shatterIce(model, t, blockCF, w, h, seed or 7)
	end
	return model
end

-- The pet's block type: its first layer's look (a holiday creature: the Present Block).
local function petBlock(creatureId: string): string
	if CreatureConfig.IsHoliday(creatureId) then
		return "PresentBlock"
	end
	local creature = CreatureConfig.Get(creatureId)
	local layer = LayerConfig.Layers[creature and creature.FirstLayer or 1]
	return layer and layer.Id or "FreshSnow"
end

-- Freezes the selected pet in ice sized to it (kind "Clear", "Real", "Shatter"), or frees it (kind nil). The ice is
-- the pet's child, so it moves with the pet.
function StageKit.Freeze(pet: Model, kind: string?)
	local old = pet:FindFirstChild("StageIce")
	if old then
		remove(old)
	end
	pet:SetAttribute("Ice", kind)
	if not kind then
		return
	end
	local creature = pet:GetAttribute("Creature")
	local box, size = visibleBox(pet)
	local share = IceLooks.BlockWidthShare
	local h = math.max(size.Y * 1.14, math.max(size.X, size.Z) / share * 1.06, 3)
	local bottom = box.Position.Y - size.Y / 2 - h * 0.02
	local turn = pet:GetPivot().Rotation
	local blockCF = CFrame.new(box.Position.X, bottom + h / 2, box.Position.Z) * turn
	local rarity = (CreatureConfig.Get(creature) or {}).Rarity or "Common"
	local seed = (string.len(creature) * 31 + math.floor(h * 10)) % 1000
	local ice = StageKit.MakeIce(kind, petBlock(creature), blockCF, h, rarity, seed)
	ice.Parent = pet
end

---------------------------------------------------------------------------------------------------------------------
-- avatars
---------------------------------------------------------------------------------------------------------------------

-- BAKE(model, transforms): poses a model whose joints don't animate in Edit mode (as edit_stage.py's BAKE): every
-- part keeps its offset to the joint part it is welded to; each joint part is placed through its joint from the root
-- out; then every part is anchored and the joints and welds removed. transforms: { [joint name] = CFrame }.
local function bake(model: Model, transforms)
	local joints, welds = {}, {}
	for _, j in model:GetDescendants() do
		if j:IsA("Motor6D") and j.Part0 and j.Part1 then
			table.insert(joints, { j.Part0, j.Part1, j.C0, j.C1, j.Name })
		elseif j:IsA("AnimationConstraint") and j.Attachment0 and j.Attachment1 then
			table.insert(joints, { j.Attachment0.Parent, j.Attachment1.Parent, j.Attachment0.CFrame, j.Attachment1.CFrame, j.Name })
		elseif (j:IsA("Weld") or j:IsA("WeldConstraint") or j:IsA("ManualWeld")) and j.Part0 and j.Part1 then
			table.insert(welds, { j.Part0, j.Part1 })
		end
	end
	local rest = {}
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			rest[p] = p.CFrame
		end
	end
	local bone, isBone = {}, {}
	for _, j in joints do
		isBone[j[2]] = true
		isBone[j[1]] = isBone[j[1]] or false
	end
	for p in rest do
		if isBone[p] ~= nil then
			bone[p] = p
		end
	end
	local changed = true
	while changed do
		changed = false
		for _, w in welds do
			local a, b = w[1], w[2]
			if bone[a] and not bone[b] then
				bone[b] = bone[a]
				changed = true
			elseif bone[b] and not bone[a] then
				bone[a] = bone[b]
				changed = true
			end
		end
	end
	local posed = {}
	for p, v in isBone do
		if v == false then
			posed[p] = rest[p]
		end
	end
	local guard = 0
	repeat
		guard += 1
		local progress = false
		for _, j in joints do
			local p0, p1 = j[1], j[2]
			if posed[p0] and not posed[p1] then
				posed[p1] = posed[p0] * j[3] * (transforms[j[5]] or CFrame.identity) * j[4]:Inverse()
				progress = true
			end
		end
	until not progress or guard > 50
	for _, j in model:GetDescendants() do
		if j:IsA("JointInstance") or j:IsA("WeldConstraint") or j:IsA("AnimationConstraint") or j:IsA("BallSocketConstraint") then
			j:Destroy()
		end
	end
	for p, cf in rest do
		p.Anchored = true
		local b = bone[p]
		if b and posed[b] then
			p.CFrame = posed[b] * rest[b]:ToObjectSpace(cf)
		end
	end
end

local function rigs(): Folder
	return folder(HOME, "Rigs")
end

-- The unposed avatar every pose starts from (kept in ServerStorage.ThumbnailStage.Rigs).
function StageKit.MakeRestRig(): Model
	local old = rigs():FindFirstChild("Avatar")
	if old then
		old:Destroy()
	end
	local desc = Instance.new("HumanoidDescription")
	for key, id in StageKit.AvatarItems do
		if key == "HairAccessory" then
			desc.HairAccessory = tostring(id)
		else
			(desc :: any)[key] = id
		end
	end
	desc.Face = 0
	for _, key in { "HeadColor", "TorsoColor", "LeftArmColor", "RightArmColor", "LeftLegColor", "RightLegColor" } do
		(desc :: any)[key] = StageKit.Skin
	end
	local rig = Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
	rig.Name = "Avatar"
	for _, d in rig:GetDescendants() do
		if d:IsA("LocalScript") or d:IsA("Script") or d:IsA("Animator") then
			d:Destroy()
		end
		if d:IsA("Decal") and d.Parent and d.Parent.Name == "Head" then
			d:Destroy()
		end
	end
	local PlayerHats = require(GAME.PlayerHats)
	PlayerHats.Dress(rig, true)
	rig.HumanoidRootPart.Transparency = 1
	rig.Parent = rigs()
	return rig
end

-- the smug face drawn for the Titan thumbnail (compose_titan_player.draw_face; ThumbnailStage.SmugFace, run-length
-- coded), painted into an EditableImage: nothing uploaded. EditableImages aren't saved with a place, so the plugin
-- paints it again when the stage opens (StageKit.RefreshFaces).
local smugImage = nil
local function smugContent()
	if smugImage then
		return Content.fromObject(smugImage)
	end
	local data = require(HOME:WaitForChild("SmugFace"))
	local n = 256
	local pixels = buffer.create(n * n * 4)
	local o = 0
	-- (the codes run past "Z": "[", "_", "a"...)
	for code, count in string.gmatch(data, "(%D)(%d+)") do
		local v = string.byte(code) - 65
		local alpha = (v // 2) * 17
		local white = v % 2 == 1
		local r, g, b = if white then 255 else 22, if white then 255 else 22, if white then 255 else 28
		for _ = 1, tonumber(count) do
			buffer.writeu8(pixels, o, r)
			buffer.writeu8(pixels, o + 1, g)
			buffer.writeu8(pixels, o + 2, b)
			buffer.writeu8(pixels, o + 3, alpha)
			o += 4
		end
	end
	local image = AssetService:CreateEditableImage({ Size = Vector2.new(n, n) })
	image:WritePixelsBuffer(Vector2.zero, Vector2.new(n, n), pixels)
	smugImage = image
	return Content.fromObject(image)
end

function StageKit.SetFace(avatar: Model, face: string)
	local head = avatar:FindFirstChild("Head")
	assert(head, "no head")
	for _, d in head:GetChildren() do
		if (d:IsA("Decal") and d.Name == "face") or d.Name == "SmugFacePlate" then
			remove(d)
		end
	end
	local decal = Instance.new("Decal")
	decal.Name = "face"
	decal.Face = Enum.NormalId.Front
	if face == "Smug" then
		-- an EditableImage decal doesn't draw on the R15 head's mesh, only on a plain part: a thin invisible plate on
		-- the face carries it
		local plate = Instance.new("Part")
		plate.Name = "SmugFacePlate"
		plate.Transparency = 1
		plate.Size = Vector3.new(head.Size.X * 0.9, head.Size.Y * 0.9, 0.05)
		plate.CFrame = head.CFrame * CFrame.new(0, 0, -head.Size.Z / 2 - 0.03)
		quiet(plate)
		plate.CanQuery = false
		plate.Parent = head
		decal.TextureContent = smugContent()
		decal.Parent = plate
	else
		decal.Texture = "rbxasset://textures/face.png" -- (the default Smile)
		decal.Parent = head
	end
	avatar:SetAttribute("Face", face)
end

-- EditableImages aren't saved: paints every smug face again (the plugin calls this when the stage opens).
function StageKit.RefreshFaces()
	for _, d in StageKit.Root():GetDescendants() do
		if d.Name == "SmugFacePlate" then
			local decal = d:FindFirstChild("face")
			if decal then
				decal.TextureContent = smugContent()
			end
		end
	end
end

local function toolInfo(toolId: string)
	local tier = tonumber(string.match(toolId, "%d+"))
	for _, t in UpgradeConfig.Tools do
		if t.Tier == tier then
			return t
		end
	end
	for _, t in UpgradeConfig.ExclusiveTools or {} do
		if t.Tier == tier then
			return t
		end
	end
	return { Tier = tier, Name = toolId, Family = "Pick" }
end

-- A tool template's visible parts as one anchored Model, its Handle at `handleCF`.
local function toolModel(toolId: string, handleCF: CFrame): Model
	local template = TEMPLATES.ToolTemplates[toolId]
	local handle = template:FindFirstChild("Handle")
	local model = Instance.new("Model")
	for _, part in template:GetDescendants() do
		if part:IsA("BasePart") and (part ~= handle or part.Transparency < 1) then
			local copy = part:Clone()
			for _, c in copy:GetChildren() do
				if c:IsA("JointInstance") or c:IsA("WeldConstraint") or c:IsA("Trail") then
					c:Destroy()
				end
			end
			copy.CFrame = handleCF * handle.CFrame:ToObjectSpace(part.CFrame)
			copy.Anchored, copy.CanCollide, copy.CanTouch = true, false, false
			copy.Parent = model
		end
	end
	model:SetAttribute("Tool", toolId)
	return model
end

-- Puts a tool in the avatar's right hand with its family's grip (as PickService holds it), turned for the pose.
local function attachTool(avatar: Model, toolId: string?)
	local old = avatar:FindFirstChild("HeldTool")
	if old then
		remove(old)
	end
	avatar:SetAttribute("HeldTool", toolId or "")
	if not toolId or toolId == "" then
		return
	end
	local hand = avatar:FindFirstChild("RightHand")
	local attachment = hand and hand:FindFirstChild("RightGripAttachment")
	assert(attachment, "no right hand")
	local pose = StageKit.Poses[avatar:GetAttribute("Pose") or "Standing"] or StageKit.Poses.Standing
	local handleCF
	local root = avatar:FindFirstChild("HumanoidRootPart")
	if pose.Aim and root then
		-- a tool's handle runs along its +Y (grip to head) with its striking side toward -X (tools_tiers.py)
		local shaft = Vector3.new(table.unpack(pose.Aim.Shaft)).Unit
		local strike = Vector3.new(table.unpack(pose.Aim.Strike))
		strike = (strike - shaft * strike:Dot(shaft)).Unit
		local x = -strike
		local rotation = CFrame.fromMatrix(Vector3.zero, x, shaft, x:Cross(shaft))
		handleCF = CFrame.new(attachment.WorldPosition) * root.CFrame.Rotation * rotation
	else
		local grip = SwingConfig.Family(toolInfo(toolId).Family).Grip
		local turn = CFrame.Angles(math.rad(pose.Tool or 0), 0, 0) * CFrame.Angles(0, math.rad(pose.ToolTwist or 0), 0)
		handleCF = attachment.WorldCFrame * turn * grip:Inverse()
	end
	local model = toolModel(toolId, handleCF)
	model.Name = "HeldTool"
	model.Parent = avatar
end

-- The look back over the shoulder: the head (and a little of the waist) turned toward the camera, kept as LookYaw and
-- LookPitch until the button is pressed again.
local function lookAngles(rootCF: CFrame, cameraPos: Vector3): (number, number)
	local head = rootCF.Position + rootCF.UpVector * 2.6
	local to = rootCF:VectorToObjectSpace(cameraPos - head)
	local yaw = math.atan2(-to.X, -to.Z)
	local pitch = math.atan2(to.Y, Vector2.new(to.X, to.Z).Magnitude)
	return math.deg(yaw), math.deg(pitch)
end

local function deg(t): CFrame
	return CFrame.Angles(math.rad(t[1]), math.rad(t[2]), math.rad(t[3]))
end

-- Builds the avatar again from the rest rig: its spot (the HumanoidRootPart's), size, pose, look, face and tool.
function StageKit.Repose(avatar: Model?, rootCF: CFrame, state): Model
	local rest = rigs():FindFirstChild("Avatar") or StageKit.MakeRestRig()
	local rig = rest:Clone()
	rig:PivotTo(rootCF)
	local pose = StageKit.Poses[state.Pose] or StageKit.Poses.Standing
	local transforms = {}
	for joint, angles in pose.Joints do
		transforms[joint] = deg(angles)
	end
	if state.Look == "Back" then
		-- the waist takes a third of the turn (at most 45 degrees), the neck the rest (at most 90)
		local yaw, pitch = state.LookYaw or 0, state.LookPitch or 0
		local waist = math.clamp(yaw / 3, -45, 45)
		local neck = math.clamp(yaw - waist, -90, 90)
		transforms.Waist = (transforms.Waist or CFrame.identity) * CFrame.Angles(0, math.rad(waist), 0)
		transforms.Neck = CFrame.Angles(0, math.rad(neck), 0) * CFrame.Angles(math.rad(math.clamp(pitch, -35, 35)), 0, 0)
			* CFrame.Angles(0, 0, math.rad(-6))
	end
	bake(rig, transforms)
	rig:SetAttribute("Pose", state.Pose or "Standing")
	rig:SetAttribute("Look", state.Look or "")
	rig:SetAttribute("LookYaw", state.LookYaw)
	rig:SetAttribute("LookPitch", state.LookPitch)
	rig:SetAttribute("StageKind", "Avatar")
	StageKit.SetFace(rig, state.Face or "Smile")
	attachTool(rig, state.HeldTool)
	if avatar then
		local scale = avatar:GetScale()
		rig.Parent = props()
		if math.abs(scale - 1) > 1e-3 then
			rig:ScaleTo(scale)
		end
		takeOver(avatar, rig)
	end
	return rig
end

local function stateOf(avatar: Model)
	return {
		Pose = avatar:GetAttribute("Pose") or "Standing",
		Look = avatar:GetAttribute("Look") or "",
		LookYaw = avatar:GetAttribute("LookYaw"),
		LookPitch = avatar:GetAttribute("LookPitch"),
		Face = avatar:GetAttribute("Face") or "Smile",
		HeldTool = avatar:GetAttribute("HeldTool") or "",
	}
end

local function rootOf(avatar: Model): CFrame
	local root = avatar:FindFirstChild("HumanoidRootPart")
	return if root then root.CFrame else avatar:GetPivot()
end

-- A pose button: the body's pose (the look back is kept); "LookBack" turns the head to the camera (`camera`: where the
-- camera is now) and keeps the body's pose.
function StageKit.Pose(avatar: Model, pose: string, camera: CFrame?): Model
	local state = stateOf(avatar)
	if pose == "LookBack" then
		local yaw, pitch = lookAngles(rootOf(avatar), (camera or Workspace.CurrentCamera.CFrame).Position)
		state.Look, state.LookYaw, state.LookPitch = "Back", yaw, pitch
	else
		assert(StageKit.Poses[pose], "unknown pose " .. pose)
		state.Pose = pose
		if pose == "Standing" then
			state.Look = ""
		end
	end
	return StageKit.Repose(avatar, rootOf(avatar), state)
end

function StageKit.Face(avatar: Model, face: string)
	StageKit.SetFace(avatar, face)
end

-- The tool in the avatar's hand (toolId "Tool1".."Tool20", or nil for empty hands).
function StageKit.Hand(avatar: Model, toolId: string?)
	attachTool(avatar, toolId)
end

---------------------------------------------------------------------------------------------------------------------
-- lighting
---------------------------------------------------------------------------------------------------------------------

local function clearStageLights()
	local root = StageKit.Root()
	for _, name in { "Lights", "Aurora" } do
		local f = root:FindFirstChild(name)
		if f then
			remove(f)
		end
	end
end

local function grade(props_)
	local cc = Lighting:FindFirstChild("StageGrade") or Instance.new("ColorCorrectionEffect")
	cc.Name = "StageGrade"
	cc.Brightness, cc.Contrast, cc.Saturation, cc.TintColor = 0, 0, 0, Color3.new(1, 1, 1)
	for k, v in props_ do
		(cc :: any)[k] = v
	end
	cc.Enabled = true
	cc.Parent = Lighting
end

local function aurora()
	local spec = LightingConfig.Aurora
	local f = folder(StageKit.Root(), "Aurora")
	for index, curtain in spec.Curtains do
		local angle = math.rad(curtain.Angle) -- (this puts the game's curtains over the set's backdrop, +Z)
		local centre = Vector3.new(math.sin(angle) * curtain.Distance, curtain.Height, -math.cos(angle) * curtain.Distance)
		local along = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local anchor = Instance.new("Part")
		anchor.Name = "Curtain" .. index
		anchor.Transparency, anchor.Size = 1, Vector3.one
		quiet(anchor)
		anchor.CanQuery = false
		anchor.CFrame = CFrame.new(centre)
		anchor.Parent = f
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		a0.CFrame = CFrame.lookAt(-along * curtain.Length / 2, -along * curtain.Length / 2 + Vector3.yAxis)
		a1.CFrame = CFrame.lookAt(along * curtain.Length / 2, along * curtain.Length / 2 + Vector3.yAxis)
		a0.Parent, a1.Parent = anchor, anchor
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = a0, a1
		beam.Texture = "rbxassetid://" .. spec.Texture
		beam.TextureMode = Enum.TextureMode.Wrap
		beam.TextureLength = curtain.Length / 3
		beam.Width0, beam.Width1 = curtain.Width, curtain.Width * 0.8
		beam.Color = ColorSequence.new(curtain.Colour)
		beam.LightEmission, beam.Brightness, beam.LightInfluence = spec.LightEmission, spec.Brightness, 0
		beam.FaceCamera, beam.Segments = true, spec.Segments
		beam.CurveSize0, beam.CurveSize1 = spec.Ripple.Size * 0.7 * (if index % 2 == 0 then 1 else -1), -spec.Ripple.Size * 0.7 * (if index % 2 == 0 then 1 else -1)
		beam.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, spec.Transparency),
			NumberSequenceKeypoint.new(0.8, spec.Transparency), NumberSequenceKeypoint.new(1, 1),
		})
		beam.Parent = anchor
	end
end

-- The Studio look's lights round `target` (the selection's middle and size, else the camera's focus).
local function studioLights(target: Vector3, size: number, cameraPos: Vector3)
	local f = folder(StageKit.Root(), "Lights")
	local toCam = (cameraPos - target) * Vector3.new(1, 0, 1)
	toCam = if toCam.Magnitude > 0.1 then toCam.Unit else Vector3.new(0, 0, -1)
	local side = toCam:Cross(Vector3.yAxis)
	local s = math.max(size, 4)
	local function spot(name: string, pos: Vector3, colour: Color3, brightness: number, angle: number)
		local holder = Instance.new("Part")
		holder.Name = name
		holder.Transparency, holder.Size = 1, Vector3.one
		quiet(holder)
		holder.CanQuery = false
		holder.CFrame = CFrame.lookAt(pos, target)
		holder.Parent = f
		local light = Instance.new("SpotLight")
		light.Color, light.Brightness, light.Range, light.Angle, light.Shadows = colour, brightness, s * 4, angle, true
		light.Face = Enum.NormalId.Front
		light.Parent = holder
	end
	spot("Key", target + toCam * s * 1.3 + side * s * 0.6 + Vector3.yAxis * s * 0.9, Color3.fromRGB(255, 244, 228), 3.2, 60)
	spot("RimCyan", target - toCam * s * 0.8 - side * s * 0.9 + Vector3.yAxis * s * 0.5, Color3.fromRGB(70, 220, 255), 12, 70)
	spot("RimPink", target - toCam * s * 0.8 + side * s * 0.9 + Vector3.yAxis * s * 0.5, Color3.fromRGB(255, 90, 200), 10, 70)
	spot("Fill", target + toCam * s * 1.1 - side * s * 0.8 + Vector3.yAxis * s * 0.1, Color3.fromRGB(150, 180, 255), 1.2, 80)
end

-- A lighting preset: BrightDay, GoldenSunset, AuroraNight, Studio. `target` (optional): the Studio look's subject.
function StageKit.SetLighting(name: string, target: { Instance }?)
	clearStageLights()
	local base = ({ BrightDay = "Day", GoldenSunset = "PinkDusk", AuroraNight = "Night", Studio = "Day" })[name]
	assert(base, "unknown look " .. tostring(name))
	LightingConfig.Apply(Lighting, base)
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	local sky = Lighting:FindFirstChildOfClass("Sky")
	if sky then
		sky.Parent = Lighting -- (the Studio look takes it away)
	end
	Lighting.FogEnd, Lighting.FogStart = 100000, 0
	if name == "BrightDay" then
		-- punchy and saturated: a clearer sky, brighter, more colour
		if atmosphere then
			atmosphere.Density = atmosphere.Density * 0.6
			atmosphere.Haze = atmosphere.Haze * 0.5
		end
		Lighting.ExposureCompensation = Lighting.ExposureCompensation + 0.15
		grade({ Saturation = 0.28, Contrast = 0.12, Brightness = 0.02 })
	elseif name == "GoldenSunset" then
		Lighting.ClockTime = 17.55
		-- (the pink dusk's sky, graded warm gold)
		Lighting.ColorShift_Top = Color3.fromRGB(255, 186, 96)
		Lighting.OutdoorAmbient = Color3.fromRGB(150, 122, 110)
		Lighting.Brightness = math.max(Lighting.Brightness, 2.4)
		if atmosphere then
			atmosphere.Color = Color3.fromRGB(255, 200, 130)
			atmosphere.Decay = Color3.fromRGB(255, 150, 60)
			atmosphere.Glare, atmosphere.Haze = 0.6, 1.6
		end
		grade({ Saturation = 0.22, Contrast = 0.1, TintColor = Color3.fromRGB(255, 238, 214) })
	elseif name == "AuroraNight" then
		aurora()
		grade({ Saturation = 0.18, Contrast = 0.1, TintColor = Color3.fromRGB(220, 236, 255) })
	elseif name == "Studio" then
		-- a dark stage: no sky, the distance fogged black, the sun and the ambient light off; a key light and two
		-- coloured rim lights on the subject
		if atmosphere then
			remove(atmosphere)
		end
		-- (with no Sky Roblox draws its default blue sky: midnight darkens the skybox nearly to black instead)
		if sky then
			sky.StarCount = 0
			sky.CelestialBodiesShown = false
		end
		Lighting.ClockTime = 0
		Lighting.Brightness = 0
		Lighting.Ambient = Color3.fromRGB(14, 16, 24)
		Lighting.OutdoorAmbient = Color3.fromRGB(10, 12, 20)
		Lighting.EnvironmentDiffuseScale, Lighting.EnvironmentSpecularScale = 0, 0.3
		Lighting.FogColor = Color3.fromRGB(6, 8, 14)
		Lighting.FogStart, Lighting.FogEnd = 70, 160
		Lighting.ExposureCompensation = 0
		grade({ Saturation = 0.15, Contrast = 0.1 })
		local camera = Workspace.CurrentCamera
		local middle, size = camera.Focus.Position, 8
		local parts = {}
		for _, item in target or {} do
			if item:IsA("BasePart") then
				table.insert(parts, item)
			end
			for _, d in item:GetDescendants() do
				if d:IsA("BasePart") and d.Transparency < 1 then
					table.insert(parts, d)
				end
			end
		end
		if #parts > 0 then
			local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
			for _, p in parts do
				lo, hi = lo:Min(p.Position - p.Size / 2), hi:Max(p.Position + p.Size / 2)
			end
			middle, size = (lo + hi) / 2, (hi - lo).Magnitude * 0.6
		end
		studioLights(middle, size, camera.CFrame.Position)
	end
	Lighting:SetAttribute("StageLook", name)
end

---------------------------------------------------------------------------------------------------------------------
-- reset
---------------------------------------------------------------------------------------------------------------------

-- Everything back on the shelf as built: each prop at its home, its own size, pets in their Normal look without ice,
-- avatars standing with their own face and tool; a copy of a prop (the same StageId twice) is removed. Bright day.
function StageKit.Reset(): string
	local seen, moved, removed = {}, 0, 0
	for _, prop in props():GetChildren() do
		local id = prop:IsA("Model") and prop:GetAttribute("StageId")
		if id then
			if seen[id] then
				remove(prop)
				removed += 1
				continue
			end
			seen[id] = true
			local home = prop:GetAttribute("StageHome")
			local kind = prop:GetAttribute("StageKind")
			local built = prop:GetAttribute("BuiltScale") or 1
			if kind == "Pet" and (prop:GetAttribute("Variant") ~= "Normal" or prop:GetAttribute("Ice")) then
				prop:SetAttribute("Ice", nil)
				prop = StageKit.SetVariant(prop, "Normal")
			end
			if kind == "Avatar" then
				local defaults = { Pose = "Standing", Look = "", Face = "Smile", HeldTool = prop:GetAttribute("Default") or "" }
				prop = StageKit.Repose(prop, rootOf(prop), defaults)
			end
			if math.abs(prop:GetScale() - built) > 1e-4 then
				prop:ScaleTo(built)
			end
			prop:PivotTo(home)
			moved += 1
		end
	end
	StageKit.SetLighting("BrightDay")
	return `{moved} props back on the shelf, {removed} copies removed`
end

---------------------------------------------------------------------------------------------------------------------
-- the build (build_stage.py, one step a call)
---------------------------------------------------------------------------------------------------------------------

local function clone(template: Instance): Model
	local copy = template:Clone()
	if copy:IsA("BasePart") then
		local model = Instance.new("Model")
		copy.Parent = model
		model.PrimaryPart = copy
		copy = model
	end
	anchorAll(copy)
	return copy :: Model
end

local function fromTemplate(template: Instance, scale: number?)
	return function(cf: CFrame)
		local copy = clone(template)
		if scale and scale ~= 1 then
			copy:ScaleTo(copy:GetScale() * scale)
		end
		copy:PivotTo(cf) -- (a template's front, its LookVector, faces the walkway; the row then sets it on the ground)
		return copy
	end
end

-- a backdrop mountain: square rock pyramids (four corner wedges each: a CornerWedgePart's peak is its +X, top, -Z
-- corner, over its whole base) with snow caps a hair bigger over their tops, `h` studs tall, a lower second peak beside
local function mountain(h: number, seed: number)
	return function(cf: CFrame)
		local rng = Random.new(seed)
		local model = Instance.new("Model")
		local function pyramid(base: CFrame, half: number, height: number, colour: Color3, material: Enum.Material)
			for i = 0, 3 do
				local wedge = Instance.new("CornerWedgePart")
				wedge.Size = Vector3.new(half, height, half)
				wedge.Color, wedge.Material = colour, material
				quiet(wedge, true)
				wedge.CFrame = base * CFrame.Angles(0, math.rad(90 * i), 0) * CFrame.new(-half / 2, height / 2, half / 2)
				wedge.Parent = model
			end
		end
		local function peak(base: CFrame, height: number, half: number)
			pyramid(base, half, height, Color3.fromRGB(104, 112, 130), Enum.Material.Slate)
			local cap = height * 0.4
			local apex = base * CFrame.new(0, height + height * 0.012, 0)
			local capHalf = half * cap / height * 1.06
			pyramid(apex * CFrame.new(0, -cap * 1.06, 0), capHalf, cap * 1.06, Color3.fromRGB(242, 247, 255), Enum.Material.Snow)
		end
		local half = h * rng:NextNumber(0.8, 0.95)
		peak(cf * CFrame.Angles(0, math.rad(rng:NextNumber(-12, 12)), 0), h, half)
		local h2 = h * rng:NextNumber(0.55, 0.7)
		peak(cf * CFrame.new(half * 0.75, 0, half * 0.25) * CFrame.Angles(0, math.rad(45 + rng:NextNumber(-10, 10)), 0), h2, h2 * 0.95)
		model.WorldPivot = cf
		return model
	end
end

local function snowHill(w: number, h: number)
	return function(cf: CFrame)
		local model = Instance.new("Model")
		local part = Instance.new("Part")
		part.Shape = Enum.PartType.Cylinder
		part.Size = Vector3.new(w, w, w) -- (a squashed ball: a Ball can't be stretched, so a SpecialMesh does it)
		part.Color, part.Material = Color3.fromRGB(242, 247, 255), Enum.Material.Snow
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Scale = Vector3.new(1, h * 2 / w, 1)
		mesh.Parent = part
		quiet(part, true)
		part.CFrame = cf
		part.Parent = model
		model.PrimaryPart = part
		return model
	end
end

-- a sky backdrop: a big panel with the game's daytime sky colours, unaffected by light (put it behind a subject)
local function skyPanel(cf: CFrame)
	local model = Instance.new("Model")
	local part = Instance.new("Part")
	part.Name = "SkyPanel"
	part.Size = Vector3.new(160, 90, 0.4)
	part.Material = Enum.Material.SmoothPlastic
	part.Color = Color3.fromRGB(150, 200, 255)
	part.CastShadow = false
	quiet(part)
	part.CFrame = cf * CFrame.new(0, 45, 0)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.LightInfluence = 0
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 4
	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BorderSizePixel = 0
	frame.BackgroundColor3 = Color3.new(1, 1, 1)
	frame.Parent = gui
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	gradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(58, 132, 230)),
		ColorSequenceKeypoint.new(0.6, Color3.fromRGB(140, 196, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(232, 244, 255)),
	})
	gradient.Parent = frame
	gui.Parent = part
	part.Parent = model
	model.PrimaryPart = part
	return model
end

-- glowing crystals: a small cluster of the kit's pieces as cyan neon shards
local function crystals(cf: CFrame)
	local model = Instance.new("Model")
	local rng = Random.new(11)
	local names = { "IcePiece03", "IcePiece10", "IcePiece08", "IcePiece05", "IcePiece01" }
	for i, name in names do
		local template = kit():FindFirstChild(name)
		if template then
			local part = template:Clone()
			part.TextureID = ""
			part.Material = Enum.Material.Neon
			part.Color = if i % 2 == 0 then Color3.fromRGB(150, 245, 255) else CRACK
			local sz = rng:NextNumber(1.2, 2.2)
			part.Size = Vector3.new(sz * 0.42, sz, sz * 0.42)
			part.CFrame = cf * CFrame.new(rng:NextNumber(-1.2, 1.2), sz * 0.35, rng:NextNumber(-1, 1))
				* CFrame.Angles(rng:NextNumber(-0.35, 0.35), rng:NextNumber(0, 6), rng:NextNumber(-0.35, 0.35))
			quiet(part)
			part.Parent = model
		end
	end
	model.WorldPivot = cf
	return model
end

local function kitPiece(name: string, scale: number, layer: number)
	return function(cf: CFrame)
		local template = kit():FindFirstChild(name)
		if not template then
			return nil
		end
		local part = template:Clone()
		part.Size = template.Size * scale
		if part.TextureID ~= "" then
			part.TextureID = IceLooks.Textures[IceLooks.LayerLooks[layer].Atlas] or part.TextureID
		end
		part.Transparency = if name:match("Glass") or name:match("Shell") then part.Transparency else 0
		part.CFrame = cf * template.CFrame.Rotation
		local model = clone(part)
		part:Destroy()
		return model
	end
end

local STEPS = {}

function STEPS.world()
	local root = StageKit.Root()
	for _, c in root:GetChildren() do
		c:Destroy()
	end
	shelf():SetAttribute("NextZ", nil)
	local terrain = Workspace.Terrain
	terrain:Clear()
	-- the snowy ground (its surface at y 0: smooth terrain draws a filled layer's surface 2 studs above its top)
	for x = -1000, 999, 500 do
		for z = -1000, 999, 500 do
			terrain:FillBlock(CFrame.new(x + 250, -8, z + 250), Vector3.new(500, 12, 500), Enum.Material.Snow)
		end
		task.wait()
	end
	local rng = Random.new(2612)
	-- hills behind the set (+Z), mountains far beyond; nothing on the shelf's side (-Z)
	for i = 1, 14 do
		local x, z = rng:NextNumber(-320, 320), rng:NextNumber(130, 300)
		if math.abs(x) < 60 and z < 170 then
			x += if x < 0 then -70 else 70
		end
		local r = rng:NextNumber(40, 85)
		terrain:FillBall(Vector3.new(x, -r * 0.62, z), r, Enum.Material.Snow)
	end
	for i = 1, 11 do
		local x, z = -620 + (i - 1) * 124 + rng:NextNumber(-30, 30), rng:NextNumber(520, 720)
		local r = rng:NextNumber(150, 240)
		terrain:FillBall(Vector3.new(x, -r * 0.35, z), r, Enum.Material.Snow)
		terrain:FillBall(Vector3.new(x + rng:NextNumber(-40, 40), -r * 0.45, z - r * 0.35), r * 0.55, Enum.Material.Rock)
		task.wait()
	end
	-- a frozen pond off to the left of the set
	terrain:FillCylinder(CFrame.new(-70, -2.2, 60), 4, 26, Enum.Material.Ice)
	-- pines on the hills
	local set = folder(root, "Set")
	local pines = TEMPLATES.Scenery.Pines
	local kinds = { pines:FindFirstChild("PineTall"), pines:FindFirstChild("PineShort") }
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { terrain }
	local placed = 0
	for i = 1, 70 do
		local x, z = rng:NextNumber(-340, 340), rng:NextNumber(70, 330)
		if math.abs(x) < 45 and z < 120 then
			continue
		end
		local hit = Workspace:Raycast(Vector3.new(x, 300, z), Vector3.new(0, -400, 0), params)
		if hit then
			local pine = kinds[(i % 2) + 1]:Clone()
			local s = rng:NextNumber(0.8, 1.5)
			pine:ScaleTo(pine:GetScale() * s)
			pine:PivotTo(CFrame.new(hit.Position - Vector3.new(0, 0.6, 0)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0))
			anchorAll(pine)
			pine.Parent = set
			placed += 1
		end
	end
	StageKit.SetLighting("BrightDay")
	return `ground, 14 hills, 11 mountains, a pond, {placed} pines`
end

function STEPS.avatars()
	StageKit.MakeRestRig()
	local made = row("AVATARS", {
		{ id = "Avatar/A", label = "Bacon Hair (Iron Pick)", kind = "Avatar", attributes = { Default = StageKit.IronPick }, build = function(cf)
			local rig = StageKit.Repose(nil, cf * CFrame.new(0, 3, 0), { Pose = "HoldAtSide", Face = "Smile", HeldTool = StageKit.IronPick })
			return rig
		end },
		{ id = "Avatar/B", label = "Bacon Hair", kind = "Avatar", attributes = { Default = "" }, build = function(cf)
			return StageKit.Repose(nil, cf * CFrame.new(0, 3, 0), { Pose = "Standing", Face = "Smile", HeldTool = "" })
		end },
	})
	return `{#made} avatars`
end

function STEPS.pets()
	local count = 0
	local byRarity = {}
	for _, creature in CreatureConfig.Creatures do
		byRarity[creature.Rarity] = byRarity[creature.Rarity] or {}
		table.insert(byRarity[creature.Rarity], creature)
	end
	local function items(list)
		local out = {}
		for _, creature in list do
			table.insert(out, { id = "Pet/" .. creature.Id, label = creature.Name, kind = "Pet", build = function(cf)
				return StageKit.MakePet(creature.Id, cf, "Normal")
			end })
		end
		return out
	end
	for _, rarity in CreatureConfig.Rarities do
		local list = byRarity[rarity.Id]
		if list then
			count += #row("PETS: " .. string.upper(rarity.Id), items(list))
		end
	end
	count += #row("PETS: HOLIDAY", items(CreatureConfig.HolidayCreatures))
	return `{count} pets`
end

function STEPS.ice()
	local count = 0
	local H = 8
	for _, kind in StageKit.IceKinds do
		local list = {}
		for i, t in StageKit.BlockTypes do
			table.insert(list, { id = `Ice/{kind}/{t.Id}`, label = t.Name, kind = "Ice", attributes = { BlockType = t.Id, IceKind = kind }, build = function(cf)
				local ice = StageKit.MakeIce(kind, t.Id, cf * CFrame.new(0, H / 2, 0), H, nil, i * 13)
				ice.WorldPivot = cf
				return ice
			end })
		end
		count += #row(({ Clear = "ICE: CLEAR", Real = "ICE: REAL LOOK", Shatter = "ICE: MID-SHATTER" })[kind], list)
	end
	return `{count} blocks`
end

-- Rebuilds every clear block already in the stage with the current clearIce (the shelf's row and pets frozen in clear
-- ice), so a change to the look needs no rebuild: build_stage.py step clearice.
function STEPS.clearice()
	local blocks, pets = 0, 0
	for _, prop in props():GetChildren() do
		if prop:GetAttribute("StageKind") == "Ice" and prop:GetAttribute("IceKind") == "Clear" then
			local scale = prop:GetScale()
			prop:ScaleTo(1) -- (ScaleTo is absolute: built at 1, then back to its size)
			local pivot = prop:GetPivot()
			local fresh = StageKit.MakeIce("Clear", prop:GetAttribute("BlockType"), pivot * CFrame.new(0, 4, 0), 8)
			fresh.WorldPivot = pivot
			for _, child in prop:GetChildren() do
				if child:IsA("BasePart") then
					child:Destroy()
				end
			end
			for _, child in fresh:GetChildren() do
				child.Parent = prop
			end
			fresh:Destroy()
			if math.abs(scale - 1) > 1e-4 then
				prop:ScaleTo(scale)
			end
			blocks += 1
		elseif prop:GetAttribute("StageKind") == "Pet" and prop:GetAttribute("Ice") == "Clear" then
			StageKit.Freeze(prop, "Clear")
			pets += 1
		end
	end
	return `{blocks} clear blocks and {pets} frozen pets rebuilt`
end

function STEPS.tools()
	local list = {}
	for tier = 1, 20 do
		local id = "Tool" .. tier
		if TEMPLATES.ToolTemplates:FindFirstChild(id) then
			local info = toolInfo(id)
			table.insert(list, { id = "Tool/" .. id, label = `{tier} {info.Name}`, kind = "Tool", attributes = { Tool = id }, build = function(cf)
				local model = toolModel(id, cf * CFrame.new(0, 0.2, 0))
				model.WorldPivot = cf
				return model
			end })
		end
	end
	return `{#row("TOOLS (select with an avatar, then Hand pickaxe)", list)} tools`
end

function STEPS.scenery()
	local count = 0
	local pines = TEMPLATES.Scenery.Pines
	local plaza, plot, xmas = TEMPLATES.PlazaTemplates, TEMPLATES.PlotTemplates, TEMPLATES.ChristmasTemplates
	local function t(folder_: Instance, name: string, label: string?, scale: number?)
		return { id = "Scenery/" .. name, label = label or name, kind = "Scenery", build = fromTemplate(folder_[name], scale) }
	end
	count += #row("BACKDROP", {
		{ id = "Scenery/PineTall", label = "Tall pine", kind = "Scenery", build = fromTemplate(pines.PineTall) },
		{ id = "Scenery/PineShort", label = "Short pine", kind = "Scenery", build = fromTemplate(pines.PineShort) },
		{ id = "Scenery/Mountain1", label = "Snowy mountain", kind = "Scenery", build = mountain(60, 1) },
		{ id = "Scenery/Mountain2", label = "Snowy mountain (tall)", kind = "Scenery", build = mountain(90, 2) },
		{ id = "Scenery/Hill1", label = "Snow hill", kind = "Scenery", build = snowHill(50, 14) },
		{ id = "Scenery/Hill2", label = "Snow drift", kind = "Scenery", build = snowHill(24, 6) },
		{ id = "Scenery/Sky", label = "Sky backdrop", kind = "Scenery", build = skyPanel },
	})
	count += #row("PLAZA & PLOT", {
		t(plaza, "LeaderboardBoard", "Leaderboard"), t(plaza, "DailyChestStand", "Daily chest"), t(plaza, "CodesKiosk", "Codes kiosk"),
		t(plaza, "IceComet", "Ice Comet"), t(plaza, "IceCometCrater", "Comet crater"),
		t(plot, "PlotStage", "Plot stage"), t(plot, "PlotWallShort", "Plot wall (short)"), t(plot, "PlotArch", "Plot gate"),
		t(plot, "PlotWallLong", "Plot wall (long)"),
	})
	count += #row("CRYSTALS", {
		{ id = "Scenery/GlowCrystals", label = "Glowing crystals", kind = "Scenery", build = crystals },
		{ id = "Scenery/CrystalClusters", label = "Crystal clusters", kind = "Scenery", build = kitPiece("IceCrystalClusters", 0.6, 4) },
		{ id = "Scenery/BaseCrystals1", label = "Base crystals 1", kind = "Scenery", build = kitPiece("IceV1Crystals", 0.6, 2) },
		{ id = "Scenery/BaseCrystals2", label = "Base crystals 2", kind = "Scenery", build = kitPiece("IceV2Crystals", 0.6, 3) },
		{ id = "Scenery/MythicCrystals", label = "Mythic crystals", kind = "Scenery", build = kitPiece("IceMythicGlow", 0.6, 5) },
		{ id = "Scenery/Chunk1", label = "Ice chunk", kind = "Scenery", build = kitPiece("IceChunk1", 0.8, 2) },
		{ id = "Scenery/Chunk2", label = "Ice chunk", kind = "Scenery", build = kitPiece("IceChunk2", 0.8, 3) },
		{ id = "Scenery/Drifts", label = "Snow drifts", kind = "Scenery", build = kitPiece("IceDrifts", 0.6, 1) },
	})
	local list = {}
	for _, name in { "ChristmasTree", "DecoratedPine", "CandyCane", "PresentStackA", "PresentStackB", "PresentStackC", "PresentBow", "PresentTag",
		"GateDecor", "WallLightsShort", "WallLightsLong", "BoardRibbon", "KioskRibbon", "ChestRibbon" } do
		if xmas:FindFirstChild(name) then
			table.insert(list, t(xmas, name, (name:gsub("(%l)(%u)", "%1 %2"))))
		end
	end
	count += #row("CHRISTMAS", list)
	return `{count} scenery pieces`
end

function STEPS.finish()
	StageKit.SetLighting("BrightDay")
	local camera = Workspace.CurrentCamera
	camera.FieldOfView = 70
	camera.CFrame = CFrame.lookAt(Vector3.new(0, 8, -30), Vector3.new(0, 5, 0))
	camera.Focus = CFrame.new(0, 5, 0)
	local counts = {}
	for _, prop in props():GetChildren() do
		local kind = prop:GetAttribute("StageKind") or "?"
		counts[kind] = (counts[kind] or 0) + 1
	end
	local parts = {}
	for kind, n in counts do
		table.insert(parts, `{kind} {n}`)
	end
	table.sort(parts)
	return table.concat(parts, ", ")
end

-- The example scene (build_stage.py example): the Iron Pick avatar with the pick on his shoulder, standing on a snow
-- drift near the camera and looking back over his shoulder at it, and the Glacier Titan in clear ice behind, Bright day.
-- Reset Scene puts it all back. Why the drift: the camera has to be above the block's top for its top face to show;
-- from there an avatar standing on flat snow near the camera is seen steeply from above and falls out of the bottom of
-- the frame. On the drift his head comes up to near the camera's height.
StageKit.Example = {
	Eye = Vector3.new(-7.3, 17.9, -21.8), At = Vector3.new(-2.8, 11.1, -3.6), Fov = 40, -- the camera
	TitanAt = Vector3.new(7, 0, 9), TitanScale = 0.62, TitanTurn = 22, -- degrees past facing the camera: a 3/4 view
	Drift = 1.4, -- the shelf's snow drift at this scale (crest 8.4 studs), centred under the avatar
	Feet = Vector3.new(-8.4, 11.4, -9.8), Facing = Vector3.new(1, 0, 0.25), -- the avatar's root and where his body faces
}
function STEPS.example()
	StageKit.Reset()
	local avatar, titan, drift
	for _, prop in props():GetChildren() do
		local id = prop:GetAttribute("StageId")
		if id == "Avatar/A" then
			avatar = prop
		elseif id == "Pet/SpiritWhale" then
			titan = prop
		elseif id == "Scenery/Hill2" then
			drift = prop
		end
	end
	assert(avatar and titan and drift, "the Iron Pick avatar, the Glacier Titan or the snow drift isn't on the shelf")
	local view = StageKit.Example
	local camera = Workspace.CurrentCamera
	camera.FieldOfView = view.Fov
	camera.CFrame = CFrame.lookAt(view.Eye, view.At)
	camera.Focus = CFrame.new(view.At)

	-- the Titan behind, to the left, turned a little past facing the camera so its clear block shows two sides and
	-- its top
	titan:ScaleTo(titan:GetScale() * view.TitanScale)
	local y = titan:GetPivot().Y
	local at = Vector3.new(view.TitanAt.X, y, view.TitanAt.Z)
	titan:PivotTo(CFrame.lookAt(at, Vector3.new(view.Eye.X, y, view.Eye.Z)) * CFrame.Angles(0, math.rad(view.TitanTurn), 0))
	StageKit.Freeze(titan, "Clear")

	-- the drift: a squashed ball whose middle sits on the ground, so its dome rises to its crest under his feet
	drift:ScaleTo(drift:GetScale() * view.Drift)
	drift:PivotTo(CFrame.new(view.Feet.X, 0, view.Feet.Z))

	-- the avatar near the camera on the right, clear of the block, his back three-quarters to the camera, then the head
	-- turned back to the camera
	local feet = view.Feet
	avatar = StageKit.Repose(avatar, CFrame.lookAt(feet, feet + view.Facing), {
		Pose = "PickOnShoulder", Face = "Smug", HeldTool = StageKit.IronPick,
	})
	avatar = StageKit.Pose(avatar, "LookBack", camera.CFrame)
	StageKit.SetLighting("BrightDay")
	return "example scene set"
end

StageKit.EnsureTemplates = ensureTemplates

-- What a Rojo connection would have synced from the game into the stage: its server and player scripts (the stage
-- runs none). Returns their count (the plugin warns about them).
function StageKit.GameScriptsHere(): number
	local count = #game:GetService("ServerScriptService"):GetChildren()
	local starter = game:GetService("StarterPlayer"):FindFirstChild("StarterPlayerScripts")
	return count + (if starter then #starter:GetChildren() else 0)
end

function StageKit.Build(step: string): string
	local f = STEPS[step]
	assert(f, "unknown step " .. step)
	return f()
end

return StageKit
