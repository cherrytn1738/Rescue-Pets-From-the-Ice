--[[
PetLooks: the three looks of a pet (docs/GAME_DESIGN.md, "Creature roster"), all from the same model, so there are
no extra models:
  Normal      the creature's own colours.
  Silhouette  one dark shade, no glow: the shape seen inside the ice block. Eyes can be switched on separately
              (ShowEyes), for the crack stage where they become visible.
  Golden      every part turns gold, darker or lighter by its normal colour's brightness so the markings still read;
              the eyes keep their colour and glowing parts stay Neon.

Two kinds of pet:
  part-built  the 18 smaller creatures: <Id>Data / <Id>Clips modules (ReplicatedStorage.Pets.Models, PetBuild).
              Every part is named by its palette key, so a look is a pass over the parts.
  mesh        the big Legendary and Mythic pets: a template (ReplicatedStorage.PetTemplates.<Id>, copied there by
              PetService from ServerStorage; tools/studio/build_pet_templates.luau). Each moving part has a
              vertex-coloured mesh (Set "Normal"), a grey twin (Set "Gold": tinted gold for Golden, dark for the
              silhouette), its glowing bricks (Set "Glow", GlowKey; "Eye" = the eyes) and a far version (Set "Far": the
              same part on much bigger bricks, hidden; PetFollow shows it for other players' big pets far away). A
              look shows one set.
Every pet is built at its rarity's size (CreatureConfig.PetSize: a Golden pet keeps its size).

  PetLooks.Build(creatureId, cframe, look?, options?)  builds the pet standing on cframe (feet on its position,
                                                       facing its LookVector) in a look; options.Strip = drop the
                                                       sets the look doesn't show (followers: lighter)
  PetLooks.Apply(model, data, look)                    re-colours a built pet
  PetLooks.ShowEyes(model, data, on)                   the silhouette's eyes
  PetLooks.Animator(model, creatureId)                 its animator: PetAnimator (clips) or PetMotion (mesh pets)
  PetLooks.Data(creatureId) / Clips(creatureId)        the generated modules (a mesh pet's Data is { Mesh = true })
  PetLooks.IsMesh(creatureId)
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CreatureConfig = require(ReplicatedStorage.CreatureConfig)
local PetAnimator = require(script.Parent.PetAnimator)
local PetBuild = require(script.Parent.PetBuild)
local PetMotion = require(script.Parent.PetMotion)

local PetLooks = {}

PetLooks.SilhouetteColor = Color3.fromRGB(27, 36, 51)
PetLooks.GoldColor = Color3.fromRGB(255, 197, 49)

local models = script.Parent:WaitForChild("Models")
local cache = {}
local naturalSize = {}

local STUD_FACES = { "TopSurface", "BottomSurface", "FrontSurface", "BackSurface", "LeftSurface", "RightSurface" }
local DEFAULT_NOSTUD = { EY = true, IR = true, WH = true, SH = true, PU = true }

-- A big pet's template, once the server has copied them (nil: the part-built model, if there is one).
local function template(creatureId: string): Model?
	local folder = ReplicatedStorage:FindFirstChild("PetTemplates")
	local found = folder and folder:FindFirstChild(creatureId)
	return if found and found:IsA("Model") then found else nil
end

function PetLooks.IsMesh(creatureId: string): boolean
	return template(creatureId) ~= nil
end

function PetLooks.Data(creatureId: string)
	if template(creatureId) then
		return { Mesh = true, Colors = {} }
	end
	local key = creatureId .. "Data"
	if cache[key] == nil then
		local module = models:FindFirstChild(key)
		cache[key] = if module then require(module) else false
	end
	return cache[key] or nil
end

function PetLooks.Clips(creatureId: string)
	if template(creatureId) then
		return nil
	end
	local key = creatureId .. "Clips"
	if cache[key] == nil then
		local module = models:FindFirstChild(key)
		cache[key] = if module then require(module) else false
	end
	return cache[key] or nil
end

local function luminance(color: Color3): number
	return 0.2126 * color.R + 0.7152 * color.G + 0.0722 * color.B
end

local function setStuds(part: BasePart, on: boolean)
	for _, face in STUD_FACES do
		part[face] = if on then Enum.SurfaceType.Studs else Enum.SurfaceType.Smooth
	end
end

-- A mesh pet's look: which set shows, in which colour.
local function applyMesh(model: Model, look: string)
	for _, part in model:GetDescendants() do
		if not part:IsA("BasePart") then
			continue
		end
		local set = part:GetAttribute("Set")
		if set == "Normal" then
			part.Transparency = if look == "Normal" then 0 else 1
		elseif set == "Gold" then
			part.Transparency = if look == "Normal" then 1 else 0
			part.Color = if look == "Silhouette" then PetLooks.SilhouetteColor else PetLooks.GoldColor
			part.Material = if look == "Silhouette" then Enum.Material.SmoothPlastic else Enum.Material.Plastic
		elseif set == "Far" then
			part.Transparency = 1
		elseif set == "Glow" then
			if part:GetAttribute("BaseColor") == nil then
				part:SetAttribute("BaseColor", part.Color)
			end
			part.Color = part:GetAttribute("BaseColor")
			part.Material = Enum.Material.Neon
			part.Transparency = if look == "Silhouette" then 1 else 0
		end
	end
	model:SetAttribute("Look", look)
end

function PetLooks.Apply(model: Model, data, look: string)
	if data and data.Mesh then
		applyMesh(model, look)
		return
	end
	local eyes = data.Eyes or DEFAULT_NOSTUD
	local glow = data.Glow or {}
	local noStud = data.NoStud or DEFAULT_NOSTUD
	for _, part in model:GetChildren() do
		if not part:IsA("BasePart") or not data.Colors[part.Name] then
			continue
		end
		local key = part.Name
		local base = Color3.fromHex(data.Colors[key])
		if look == "Silhouette" then
			part.Color = PetLooks.SilhouetteColor
			part.Material = Enum.Material.SmoothPlastic
			setStuds(part, false)
		elseif look == "Golden" then
			if eyes[key] then
				part.Color = base
			else
				local shade = 0.5 + 0.65 * luminance(base)
				local gold = PetLooks.GoldColor
				part.Color = Color3.new(math.min(1, gold.R * shade), math.min(1, gold.G * shade), math.min(1, gold.B * shade))
			end
			if glow[key] then
				part.Material = Enum.Material.Neon
			elseif eyes[key] or noStud[key] then
				part.Material = Enum.Material.SmoothPlastic
			else
				part.Material = Enum.Material.Foil
				setStuds(part, true)
			end
		else -- Normal
			part.Color = base
			if glow[key] then
				part.Material = Enum.Material.Neon
			elseif noStud[key] then
				part.Material = Enum.Material.SmoothPlastic
			else
				part.Material = Enum.Material.Plastic
				setStuds(part, true)
			end
		end
	end
	model:SetAttribute("Look", look)
end

-- Silhouette only: the eyes show in their own colours (on) or dark again (off).
function PetLooks.ShowEyes(model: Model, data, on: boolean)
	if data and data.Mesh then
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") and part:GetAttribute("GlowKey") == "Eye" then
				part.Transparency = if on then 0 else 1
			end
		end
		return
	end
	local eyes = data.Eyes or DEFAULT_NOSTUD
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") and eyes[part.Name] and data.Colors[part.Name] then
			part.Color = if on then Color3.fromHex(data.Colors[part.Name]) else PetLooks.SilhouetteColor
			part.Material = if on and (data.Glow or {})[part.Name] then Enum.Material.Neon else Enum.Material.SmoothPlastic
		end
	end
end

-- A part-built pet's natural size (its biggest of height and length, as built), from its boxes.
local function builtSize(creatureId: string, data): number
	if naturalSize[creatureId] then
		return naturalSize[creatureId]
	end
	local top, front, back = 0, math.huge, -math.huge
	for _, bx in data.Boxes do
		local size, pos, xv, yv, zv = bx[3], bx[4], bx[5], bx[6], bx[7]
		local hy = 0.5 * (math.abs(xv.Y) * size.X + math.abs(yv.Y) * size.Y + math.abs(zv.Y) * size.Z)
		local hz = 0.5 * (math.abs(xv.Z) * size.X + math.abs(yv.Z) * size.Y + math.abs(zv.Z) * size.Z)
		top = math.max(top, pos.Y + hy)
		front = math.min(front, pos.Z - hz)
		back = math.max(back, pos.Z + hz)
	end
	naturalSize[creatureId] = math.max(top, back - front, 0.5)
	return naturalSize[creatureId]
end

function PetLooks.Build(creatureId: string, cframe: CFrame, look: string?, options): Model?
	look = look or "Normal"
	local size = CreatureConfig.PetSize(creatureId)
	local found = template(creatureId)
	if found then
		local model = found:Clone()
		local natural = found:GetAttribute("Height") or size
		if math.abs(size / natural - 1) > 0.01 then
			model:ScaleTo(size / natural)
		end
		model:PivotTo(cframe)
		applyMesh(model, look)
		if options and options.Strip then
			-- (a follower never changes its look: drop the hidden set)
			for _, part in model:GetDescendants() do
				local set = part:IsA("BasePart") and part:GetAttribute("Set")
				-- (the far version: the normal look's; KeepTwin: the grey twin stays for a variant's shell, PetVariants)
				local keep = set == "Glow" or (set == "Far" and look == "Normal") or (set == "Gold" and options.KeepTwin == true)
				if set and not keep and part.Transparency >= 1 then
					part:Destroy()
				end
			end
		end
		return model
	end
	local data = PetLooks.Data(creatureId)
	if not data then
		warn("[Pets] no model for " .. tostring(creatureId))
		return nil
	end
	local model = PetBuild(data, cframe, creatureId, nil, size / builtSize(creatureId, data))
	PetLooks.Apply(model, data, look)
	return model
end

-- The pet's animator: its clips (part-built) or its procedural motion (mesh pets). Either has Play and Step.
function PetLooks.Animator(model: Model, creatureId: string)
	if model:GetAttribute("MeshPet") then
		return PetMotion.new(model, creatureId)
	end
	local data, clips = PetLooks.Data(creatureId), PetLooks.Clips(creatureId)
	return if data and clips then PetAnimator.new(model, data, clips) else nil
end

return PetLooks
