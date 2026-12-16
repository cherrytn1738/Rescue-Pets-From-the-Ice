--[[
build_templates.luau: builds the station, tool and plot templates from the uploaded models (Edit mode only:
the command bar, or MCP execute_luau). Re-running replaces the old templates. Save the place afterwards:
the templates live in the place file (ServerStorage), not in Git.

  ONLY = nil              every building and the tools
  ONLY = "IcePickPost"    one building (all five tiers and their upgrade sets)
  ONLY = "Tools"          the tools (every tier with an uploaded model)
  ONLY = "Plot"           the plot's own parts (MapConfig.PlotModels: the arch, the ice stage, the walls)
  ONLY = "Plaza"          the plaza's parts (MapConfig.PlazaModels: the leaderboard board, the chest stand, the codes
                          kiosk, the Ice Comet and its crater)
  ONLY = "Ice"            the ice block's kit (IceLooks.KitModelId: tools/blender/ice_block.py)
  ONLY = "Christmas"      the Christmas event's decorations (MapConfig.ChristmasModels: tools/blender/christmas_decor.py)
  ONLY = "Far"            only the far stations (BuildingConfig.ModelIds[...].Far: tools/blender/buildings/far_versions.py),
                          beside the station templates already built

Out:
  ServerStorage.BuildingTemplates.<Id>.T<tier>   a Model: "Root" (its PrimaryPart: an invisible part at
      the pad centre on the ground, front -Z, carrying the named Attachments from BuildingModels), the
      station's MeshParts, and Upgrades.U1..U5 (the tier's upgrade part sets, in the station's space).
  ServerStorage.BuildingTemplates.<Id>.T<tier>Far   the far version (where uploaded: the Legendary tier): a body and
      a glow MeshPart in the station's space, nothing collides or queries; PlotService copies them to
      ReplicatedStorage.FarStations for BuildingEffects.
  ServerStorage.ToolTemplates.Tool<tier>         a Tool: an invisible Handle at the tool's Grip, its MeshParts
      welded to it (a drill's bit on a Weld BitJoint), Attachments Tip, TrailA, TrailB and Bit, a SwingTrail
      (off), the attributes Tier and Family, and its family's grip (SwingConfig).
  ServerStorage.PlotTemplates.<PlotArch|PlotStage|PlotWallLong|PlotWallShort>   a Model of MeshParts in plot
      space, its pivot at the origin on the ground; nothing collides (the plot's own Parts do). "...Trim" meshes
      are untextured with the attribute RankColour: RankService gives them the owner's rebirth colour.
  ServerStorage.PlazaTemplates.<LeaderboardBoard>   the same, in plaza-spot space (PlazaService places it).
  ServerStorage.ChristmasTemplates.<name>   the Christmas decorations, each in its own (or its target model's) space
      like the plot and plaza parts; every "...Glow" mesh Neon in one clear colour by the word in its name (Red, Gold,
      Green, Blue, Warm, Star: CHRISTMAS_GLOW), untextured. Nothing collides (DecorService adds the tree's collider).
  ServerStorage.IceTemplates.Kit   a Model of every ice block mesh in block space (its pivot on the ground at the
      middle, front -Z) at the level-1 size: the body, cracks, shape variants, layer extras, Mythic Block crystals,
      shatter pieces and chunks (IceBlockLook picks a block's parts). IceBlockService copies the folder to
      ReplicatedStorage for the clients.

Every MeshPart (store-assets/buildings/IMPORT_NOTES.md): the palette texture, white, SmoothPlastic,
RenderFidelity Automatic (Roblox's level of detail: a full server of maxed plots was 1.3M triangles at
Precise, too much for phones); "...Glow" meshes Neon and no shadow (a dark tower's: an emissive SurfaceAppearance
instead, styleDarkTower); the base Box-collides, big body parts
Hull-collide, everything else Box and no collision. The import arrives 100x too big round the Blender
origin (the pad centre), so every part is scaled back about the origin.
]]
local ONLY = ONLY_OVERRIDE -- (the MCP runner replaces this; nil = everything)

local InsertService = game:GetService("InsertService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

-- Fresh copies of the configs: Studio's require keeps the first copy it loaded in a session, so a config
-- Rojo has updated since (new ids, new attachment points) would be missed. Clones are new modules.
local fresh = Instance.new("Folder")
fresh.Name = "BuildTemplatesConfigs"
for _, name in { "BuildingConfig", "BuildingModels", "UpgradeConfig", "MapConfig", "IceLooks", "SwingTuning", "SwingConfig" } do
	ReplicatedStorage[name]:Clone().Parent = fresh
end
fresh.Parent = ServerStorage
local BuildingConfig = require(fresh.BuildingConfig)
local BuildingModels = require(fresh.BuildingModels)
local UpgradeConfig = require(fresh.UpgradeConfig)
local MapConfig = require(fresh.MapConfig)
local IceLooks = require(fresh.IceLooks)
local SwingConfig = require(fresh.SwingConfig)
fresh:Destroy()

local PALETTE = BuildingConfig.PaletteTextureId
local PRECISE = false -- Automatic level of detail for every MeshPart (store-assets/buildings/IMPORT_NOTES.md)
local report = {}

local function say(line)
	table.insert(report, line)
end

local function folder(parent: Instance, name: string): Folder
	local f = parent:FindFirstChild(name)
	if not f then
		f = Instance.new("Folder")
		f.Name = name
		f.Parent = parent
	end
	return f
end

-- An attachment frame from BuildingModels ({ Position, Out, Up }): +Y points Out (an emitter's Top), +Z
-- along Up's side, as BuildingEffects expects.
local function attachmentCFrame(a): CFrame
	local up = if a.Out.Magnitude > 0 then a.Out.Unit else Vector3.yAxis
	local look = if a.Up.Magnitude > 0 then a.Up.Unit else Vector3.zAxis
	local right = look:Cross(up)
	if right.Magnitude < 1e-3 then
		return CFrame.new(a.Position)
	end
	return CFrame.fromMatrix(a.Position, right.Unit, up)
end

-- The MeshParts of an uploaded model, scaled back to studs about the origin. `expectedHeight` (studs, the
-- model's top) tells the import scale: 100x by default, 25x for the buildings (exported at a quarter scale
-- so no part passes Roblox's 2048-stud cap), 1x for a 1:1 import.
local function load(assetId: number, expectedHeight: number?, knownFactor: number?)
	local container = InsertService:LoadAsset(assetId)
	local parts = {}
	for _, d in container:GetDescendants() do
		if d:IsA("MeshPart") then
			table.insert(parts, d)
		end
	end
	local top = 0
	for _, p in parts do
		top = math.max(top, p.Position.Y + p.Size.Y / 2)
	end
	local factor = knownFactor or 100
	if expectedHeight and not knownFactor then
		local ratio = top / expectedHeight
		factor = if ratio < 5 then 1 elseif ratio < 50 then 25 else 100
	end
	for _, p in parts do
		local rotation = p.CFrame.Rotation
		p.Size = p.Size / factor
		p.CFrame = CFrame.new(p.Position / factor) * rotation
		p.Parent = nil
	end
	container:Destroy()
	return parts, factor
end

local function style(p: MeshPart, collide: boolean, fidelity: Enum.CollisionFidelity)
	local glow = string.sub(p.Name, -4) == "Glow"
	p.Anchored = true
	p.TextureID = PALETTE
	p.Color = Color3.new(1, 1, 1)
	p.Material = if glow then Enum.Material.Neon else Enum.Material.SmoothPlastic
	p.CastShadow = not glow
	p.RenderFidelity = if PRECISE then Enum.RenderFidelity.Precise else Enum.RenderFidelity.Automatic
	p.CollisionFidelity = fidelity
	p.CanCollide = collide
	p.CanQuery = collide
	p.CanTouch = false
	p.DoubleSided = false
end

-- The Wrecking Crane's long boom and what hangs from it: it reaches out over the plot to the ice block, so it never
-- collides or catches a raycast (the camera's, the taps'), however big it is.
local FREE_PARTS = { Boom = true, BoomGlow = true, Cable = true, Chain = true, ChainGlow = true, Link = true, LinkGlow = true, Ball = true, BallGlow = true }

local function freePart(name: string): boolean
	local role = string.match(name, "^WreckingCraneT%d(.+)$")
	return role ~= nil and FREE_PARTS[role] == true
end

-- Collision: the base (the biggest footprint standing on the ground) Box-collides; big solid body parts
-- Hull-collide; trim, glow, working parts and the rest don't collide.
local function styleStation(parts)
	local base, best = nil, 0
	for _, p in parts do
		local footprint = p.Size.X * p.Size.Z
		if p.Position.Y - p.Size.Y / 2 < 0.4 and footprint > best and string.sub(p.Name, -4) ~= "Glow" then
			base, best = p, footprint
		end
	end
	for _, p in parts do
		local glow = string.sub(p.Name, -4) == "Glow"
		if p == base then
			style(p, true, Enum.CollisionFidelity.Box)
		elseif freePart(p.Name) then
			style(p, false, Enum.CollisionFidelity.Box)
		elseif not glow and p.Size.Magnitude > 6 and p.Size.X * p.Size.Y * p.Size.Z > 25 then
			style(p, true, Enum.CollisionFidelity.Hull)
		else
			style(p, false, Enum.CollisionFidelity.Box)
		end
	end
	return base
end

local function root(attachments): Part
	local r = Instance.new("Part")
	r.Name = "Root"
	r.Anchored = true
	r.CanCollide, r.CanQuery, r.CanTouch = false, false, false
	r.Transparency = 1
	r.Size = Vector3.new(1, 0.2, 1)
	r.CFrame = CFrame.identity
	for name, a in attachments do
		local att = Instance.new("Attachment")
		att.Name = name
		att.CFrame = attachmentCFrame(a)
		att.Parent = r
	end
	return r
end

-- The far version of a tier's station (tools/blender/buildings/far_versions.py: the station joined into a body and a
-- glow mesh and decimated, exported in the station's own space and scale): T<tier>Far beside the station, for
-- BuildingEffects (shown in place of another plot's station far away). `stationParts`: the station's MeshParts (to
-- check the far one sits on them); `factor`: the station's import scale.
local function buildFar(building, tier: number, out: Folder, stationParts, factor: number)
	local ids = BuildingConfig.ModelIds[building.Id]
	local farId = ids and ids.Far and ids.Far[tier]
	local old = out:FindFirstChild("T" .. tier .. "Far")
	if old then
		old:Destroy()
	end
	if not farId then
		return
	end
	local far = Instance.new("Model")
	far.Name = "T" .. tier .. "Far"
	local farParts = load(farId, nil, factor)
	for _, p in farParts do
		style(p, false, Enum.CollisionFidelity.Box)
		p.CanQuery = false
		p.Parent = far
	end
	far.WorldPivot = CFrame.identity
	far:SetAttribute("BuildingId", building.Id)
	far:SetAttribute("Tier", tier)
	far.Parent = out
	-- (it should sit exactly on the station's body: the centres of their boxes, the upgrade sets left out)
	local low, high = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, p in stationParts do
		low, high = low:Min(p.Position - p.Size / 2), high:Max(p.Position + p.Size / 2)
	end
	local farFrame, farSize = far:GetBoundingBox()
	say(string.format("%s T%dFar: %d meshes, size %.1f x %.1f x %.1f (station %.1f x %.1f x %.1f), centres %.2f apart",
		building.Id, tier, #farParts, farSize.X, farSize.Y, farSize.Z, high.X - low.X, high.Y - low.Y, high.Z - low.Z,
		(farFrame.Position - (low + high) / 2).Magnitude))
end

-- A dark tower's Legendary (BuildingConfig.DarkTowers), its upgrades and its far version: the "...Glow" meshes keep the
-- palette's purples and reds but glow strongly (SmoothPlastic with a SurfaceAppearance: the palette as its colour map,
-- an all-white emissive mask), so the cracks, the crown and the shards read at night and in pink dusk (under Neon the
-- palette's purples wash out to a dim violet); the "...Eclipse" sphere is untextured near-black, so the dusk sun can't
-- light it orange. PlotService destroys the SurfaceAppearances of a faded station (plain, like Neon made SmoothPlastic).
local WHITE_MASK = "rbxassetid://117943537825703" -- assets/textures/WhiteMask.png (group 921449746): all of it glows
local DARK_GLOW_STRENGTH = 6
local DARK_BLACK = { Eclipse = Color3.fromRGB(8, 5, 14) }
local function styleDarkTower(model: Instance, buildingId: string): number
	-- (its glow in its own accent: the tower's palette, tools/make_dark_palettes.py; the shared palette if it has none)
	local palette = (BuildingConfig.DarkPaletteIds or {})[buildingId] or PALETTE
	if palette == PALETTE then
		say(`WARNING {buildingId}: no dark palette id yet (upload it, run write_asset_ids.py): its glow stays violet`)
	end
	local glowing = 0
	for _, p in model:GetDescendants() do
		if not p:IsA("MeshPart") then
			continue
		end
		-- (a dark tower's pieces are merged into a few meshes (dark_towers.merged_role): the crown and the job piece share
		-- "...Top", whose hull would reach from a crown down to a pick at the tower's foot, so it never collides)
		if string.find(p.Name, "T5Top", 1, true) or string.find(p.Name, "Shards", 1, true) then
			p.CanCollide, p.CanQuery = false, false
		end
		if string.sub(p.Name, -4) == "Glow" then
			p.Material = Enum.Material.SmoothPlastic
			local appearance = Instance.new("SurfaceAppearance")
			appearance.Name = "DarkGlow"
			appearance.ColorMapContent = Content.fromUri(palette)
			appearance.EmissiveMaskContent = Content.fromUri(WHITE_MASK)
			appearance.EmissiveStrength = DARK_GLOW_STRENGTH
			appearance.Parent = p
			glowing += 1
		else
			for role, colour in DARK_BLACK do
				if string.sub(p.Name, -#role) == role then
					p.TextureID = ""
					p.Color = colour
				end
			end
		end
	end
	return glowing
end

local function buildBuilding(building)
	local ids = BuildingConfig.ModelIds[building.Id]
	local out = folder(folder(ServerStorage, "BuildingTemplates"), building.Id)
	for tier = 1, 5 do
		local info = BuildingModels.Buildings[building.Id][tier]
		local stationId = ids and ids.Stations[tier]
		if not stationId then
			say(`SKIPPED {building.Id} T{tier}: no asset id`)
			continue
		end
		local old = out:FindFirstChild("T" .. tier)
		if old then
			old:Destroy()
		end
		local model = Instance.new("Model")
		model.Name = "T" .. tier
		local r = root(info.Attachments)
		r.Parent = model
		model.PrimaryPart = r
		-- (the import's scale is told by the model's top: the crane's boom reaches above its tier's height)
		local parts, factor = load(stationId, math.max(info.Height or 0, info.Size.Y))
		local base = styleStation(parts)
		for _, p in parts do
			p.Parent = model
		end
		local sets = Instance.new("Folder")
		sets.Name = "Upgrades"
		sets.Parent = model
		local upgradeCount = 0
		if ids.Upgrades[tier] then
			local ups = load(ids.Upgrades[tier], nil, factor) -- (exported like its station)
			local prefix = building.Id .. "T" .. tier .. "U"
			for _, p in ups do
				local u = string.match(p.Name, "^" .. prefix .. "(%d)")
				if u then
					local set = sets:FindFirstChild("U" .. u)
					if not set then
						set = Instance.new("Model")
						set.Name = "U" .. u
						set.Parent = sets
					end
					style(p, false, Enum.CollisionFidelity.Box)
					p.Parent = set
					upgradeCount += 1
				else
					say(`  {building.Id} T{tier}: upgrade mesh {p.Name} has no U number (dropped)`)
					p:Destroy()
				end
			end
		end
		model.WorldPivot = CFrame.identity
		model:SetAttribute("BuildingId", building.Id)
		model:SetAttribute("Tier", tier)
		if info.Height and info.Size.Y > info.Height * 1.15 then
			model:SetAttribute("BodyHeight", info.Height) -- (the station's own height, under the crane's long boom: its badge)
		end
		model.Parent = out
		buildFar(building, tier, out, parts, factor)
		if tier == 5 and BuildingConfig.DarkTowers and BuildingConfig.DarkTowers[building.Id] then
			local glowing = styleDarkTower(model, building.Id)
			local far = out:FindFirstChild("T5Far")
			say(`{building.Id} T5: a dark tower, {glowing} glowing meshes{if far then ", far " .. styleDarkTower(far, building.Id) else ""}`)
		end
		local size = model:GetExtentsSize()
		local missing = {}
		for _, name in { "Work", "Hit", "Aura", "Top", "NamePlate" } do
			if not r:FindFirstChild(name) then
				table.insert(missing, name)
			end
		end
		say(string.format("%s T%d: %d meshes (import x%d), %d upgrade meshes in %d sets, base %s, size %.1f x %.1f x %.1f (manifest %.1f x %.1f x %.1f)%s",
			building.Id, tier, #parts, factor, upgradeCount, #sets:GetChildren(), base and base.Name or "NONE",
			size.X, size.Y, size.Z, info.Size.X, info.Size.Y, info.Size.Z, if #missing > 0 then " MISSING " .. table.concat(missing, ",") else ""))
		task.wait()
	end
end

-- A tool template: an invisible Handle at the tool's Grip, its MeshParts welded to it (a drill's "...Bit" on a Weld
-- BitJoint whose C0 sits on its axis, so the client can spin it), the Tip, TrailA, TrailB and Bit attachments, and a
-- SwingTrail between TrailA and TrailB (off: PickSwing turns it on during a slash).
local TOOL_GLOW_STRENGTH = 5
local function buildTool(info)
	local model = BuildingModels.Tools[info.Tier]
	if not info.ModelId or not model then
		say(`SKIPPED tool {info.Tier} {info.Name}: no asset id or attachments yet`)
		return
	end
	local out = folder(ServerStorage, "ToolTemplates")
	local old = out:FindFirstChild("Tool" .. info.Tier)
	if old then
		old:Destroy()
	end
	local tool = Instance.new("Tool")
	tool.Name = "Tool" .. info.Tier
	tool.CanBeDropped = false
	tool.RequiresHandle = true
	tool.ManualActivationOnly = true
	tool.ToolTip = info.Name
	tool:SetAttribute("Tier", info.Tier)
	tool:SetAttribute("Family", info.Family)
	local grip = attachmentCFrame(model.Attachments.Grip)
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.3, 0.3, 0.3)
	handle.Transparency = 1
	handle.CanCollide, handle.CanQuery, handle.CanTouch = false, false, false
	handle.Massless = true
	handle.CFrame = CFrame.new(grip.Position) -- (the tool's own axes: handle along +Y, the striking side toward -X)
	handle.Parent = tool
	local parts, factor = load(info.ModelId, 4.2)
	local bit
	for _, p in parts do
		style(p, false, Enum.CollisionFidelity.Box)
		p.CanQuery = false
		if string.sub(p.Name, -4) == "Glow" then
			-- (the glowing edges, cracks and runes read on snow by day: an emissive SurfaceAppearance like a dark tower's,
			-- where Neon washes out in daylight; the golden and candy-cane skins remove it, PickService)
			p.Material = Enum.Material.SmoothPlastic
			local appearance = Instance.new("SurfaceAppearance")
			appearance.Name = "ToolGlow"
			appearance.ColorMapContent = Content.fromUri(PALETTE)
			appearance.EmissiveMaskContent = Content.fromUri(WHITE_MASK)
			appearance.EmissiveStrength = TOOL_GLOW_STRENGTH
			appearance.Parent = p
		end
		p.Anchored = false
		p.Massless = true
		p.Parent = tool
		if string.sub(p.Name, -3) == "Bit" then
			bit = p
		else
			local weld = Instance.new("WeldConstraint")
			weld.Part0, weld.Part1 = handle, p
			weld.Parent = p
		end
	end
	local attachments = {}
	for _, name in { "Tip", "TrailA", "TrailB", "Bit" } do
		local a = model.Attachments[name]
		if a then
			local att = Instance.new("Attachment")
			att.Name = name
			att.CFrame = CFrame.new(-grip.Position) * attachmentCFrame(a)
			att.Parent = handle
			attachments[name] = att
		end
	end
	if bit and attachments.Bit then
		local joint = Instance.new("Weld") -- (a Weld: the character's Animator resets every Motor6D in the rig each frame)
		joint.Name = "BitJoint"
		joint.Part0, joint.Part1 = handle, bit
		joint.C0 = attachments.Bit.CFrame -- (its +Y is the bit's axis: the client turns C0 about Y)
		joint.C1 = bit.CFrame:ToObjectSpace(handle.CFrame * attachments.Bit.CFrame)
		joint.Parent = handle
	end
	if attachments.TrailA and attachments.TrailB then
		local settings = SwingConfig.Trail
		local trail = Instance.new("Trail")
		trail.Name = "SwingTrail"
		trail.Attachment0, trail.Attachment1 = attachments.TrailA, attachments.TrailB
		trail.Enabled = false
		trail.Lifetime = settings.Lifetime
		trail.MinLength = 0.05
		trail.Transparency = NumberSequence.new(settings.Transparency[1], settings.Transparency[2])
		trail.WidthScale = NumberSequence.new(settings.WidthScale[1], settings.WidthScale[2])
		trail.LightEmission = settings.LightEmission
		trail.Parent = handle
	end
	tool.Grip = SwingConfig.Family(info.Family).Grip
	tool.Parent = out
	say(string.format("Tool%d %s (%s): %d meshes (import x%d)%s", info.Tier, info.Name, info.Family, #parts, factor, if bit then ", a spinning bit" else ""))
end

local TRIM_COLOUR = Color3.fromRGB(205, 222, 240) -- RankService's colour for a plot without a rank
local PLOT_IMPORT = 10 -- tools/blender/plot_parts.py exports at a tenth (the 100-stud wall)
local function buildPlotPart(name: string, assetId: number, folderName: string?)
	local out = folder(ServerStorage, folderName or "PlotTemplates")
	local old = out:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	local model = Instance.new("Model")
	model.Name = name
	local parts = load(assetId, nil, PLOT_IMPORT)
	local trims = 0
	for _, p in parts do
		style(p, false, Enum.CollisionFidelity.Box)
		if string.sub(p.Name, -4) == "Trim" then
			p.TextureID = ""
			p.Color = TRIM_COLOUR
			p:SetAttribute("RankColour", true)
			trims += 1
		end
		p.Parent = model
	end
	model.WorldPivot = CFrame.identity
	model.Parent = out
	local size = model:GetExtentsSize()
	say(string.format("%s.%s: %d meshes (%d rank trim), size %.1f x %.1f x %.1f", out.Name, name, #parts, trims, size.X, size.Y, size.Z))
end

-- The ice block's kit: every mesh takes an ice atlas (IceBlockLook swaps in the layer's); the shell, bubbles, Mythic
-- glass, shatter pieces and chunks are just above transparent (Roblox then honours the atlas's alpha); the veins and
-- the Mythic crystal cores are Neon, untextured (coloured in game); the rest opaque.
local ICE_IMPORT = 10 -- tools/blender/ice_block.py exports at a tenth, like the plot parts
local SEE_THROUGH = { Shell = true, DenseBubbles = true, MythicGlass = true }
local function buildIceKit(assetId: number)
	local out = folder(ServerStorage, "IceTemplates")
	for _, old in out:GetChildren() do
		old:Destroy() -- (the old look options too)
	end
	local model = Instance.new("Model")
	model.Name = "Kit"
	local count = 0
	for _, p in load(assetId, nil, ICE_IMPORT) do
		local role = string.match(p.Name, "^Ice(.+)$") or p.Name
		style(p, false, Enum.CollisionFidelity.Box)
		p.TextureID = IceLooks.Textures.BlueIce
		p.CastShadow = role == "Shell" or string.match(role, "Snow$") ~= nil
		if SEE_THROUGH[role] or string.match(role, "Inner$") or string.match(role, "^Piece") or string.match(role, "^Chunk") then
			p.Transparency = IceLooks.New.ShellTransparency
		elseif role == "Veins" or role == "MythicGlow" then
			p.TextureID = ""
			p.Material = Enum.Material.Neon
			p.Color = Color3.fromRGB(150, 240, 255)
		end
		p:SetAttribute("Role", role)
		p.Parent = model
		count += 1
	end
	model.WorldPivot = CFrame.identity
	model.Parent = out
	local size = model:GetExtentsSize()
	say(string.format("IceTemplates.Kit: %d meshes, size %.1f x %.1f x %.1f", count, size.X, size.Y, size.Z))
end

if ONLY == "Ice" then
	if not IceLooks.Textures.BlueIce or not IceLooks.KitModelId then
		return "IceLooks.Textures.BlueIce or IceLooks.KitModelId is missing (tools/write_asset_ids.py)"
	end
	buildIceKit(IceLooks.KitModelId)
	return table.concat(report, "\n")
end
if not PALETTE then
	return "BuildingConfig.PaletteTextureId is missing"
end
if ONLY == "Plot" then
	for name, assetId in MapConfig.PlotModels do
		buildPlotPart(name, assetId)
		task.wait()
	end
	return table.concat(report, "\n")
end
-- The Ice Comet's asset holds two models: the comet (six rock chunks that fly apart, its glowing core) and its crater
-- (the scorched floor, the snow lip, the rim shards). IceCometService copies both to ReplicatedStorage for the clients.
local function splitComet()
	local out = ServerStorage:FindFirstChild("PlazaTemplates")
	local comet = out and out:FindFirstChild("IceComet")
	if not comet then
		return
	end
	local old = out:FindFirstChild("IceCometCrater")
	if old then
		old:Destroy()
	end
	local crater = Instance.new("Model")
	crater.Name = "IceCometCrater"
	local moved = 0
	for _, p in comet:GetChildren() do
		if string.match(p.Name, "^IceCometCrater") or string.match(p.Name, "^IceCometShards") then
			p.Parent = crater
			moved += 1
		end
	end
	crater.WorldPivot = CFrame.identity
	crater.Parent = out
	-- the glowing parts: Neon in one clear colour each (the palette's colour washed out under Neon)
	local glowColours = {
		IceCometCoreGlow = Color3.fromRGB(110, 230, 255),
		IceCometGoldGlow = Color3.fromRGB(255, 214, 64),
		IceCometShardsGlow = Color3.fromRGB(127, 245, 255),
	}
	for _, m in { comet, crater } do
		for _, p in m:GetChildren() do
			if p:IsA("MeshPart") and glowColours[p.Name] then
				p.TextureID = ""
				p.Color = glowColours[p.Name]
			end
		end
	end
	say(string.format("PlazaTemplates.IceComet: %d meshes; PlazaTemplates.IceCometCrater: %d meshes", #comet:GetChildren(), moved))
end

-- The Christmas decorations: plain plot-part styling, and each glow mesh its own clear colour (the palette washes out
-- under Neon), picked by the first of these words in its name.
local CHRISTMAS_GLOW = {
	{ "Star", Color3.fromRGB(255, 205, 60) },
	{ "Warm", Color3.fromRGB(255, 226, 160) },
	{ "Red", Color3.fromRGB(255, 64, 64) },
	{ "Gold", Color3.fromRGB(255, 190, 40) },
	{ "Green", Color3.fromRGB(70, 235, 110) },
	{ "Blue", Color3.fromRGB(70, 160, 255) },
	{ "White", Color3.fromRGB(255, 250, 235) },
}
-- (the building palette's only green is a pale sage: the fir greens get a deep pine green of their own, untextured)
local CHRISTMAS_GREEN = { Needles = Color3.fromRGB(38, 112, 68), Wreaths = Color3.fromRGB(34, 104, 62) }
if ONLY == "Christmas" then
	for name, assetId in MapConfig.ChristmasModels or {} do
		buildPlotPart(name, assetId, "ChristmasTemplates") -- (tools/blender/christmas_decor.py: the same tenth scale)
		local model = ServerStorage.ChristmasTemplates[name]
		for _, p in model:GetChildren() do
			local green = p:IsA("MeshPart") and CHRISTMAS_GREEN[string.sub(p.Name, #name + 1)]
			if green then
				p.TextureID = ""
				p.Color = green
			end
			if p:IsA("MeshPart") and string.sub(p.Name, -4) == "Glow" then
				local stem = string.sub(p.Name, 1, -5)
				for _, pick in CHRISTMAS_GLOW do
					if string.find(stem, pick[1], #name + 1, true) then
						p.TextureID = ""
						p.Color = pick[2]
						break
					end
				end
			end
		end
		task.wait()
	end
	return table.concat(report, "\n")
end
if ONLY == "Plaza" then
	for name, assetId in MapConfig.PlazaModels do
		buildPlotPart(name, assetId, "PlazaTemplates") -- (tools/blender/plaza_boards.py: the same tenth scale)
		task.wait()
	end
	splitComet()
	return table.concat(report, "\n")
end
if ONLY == "Far" then
	-- only the far stations, beside the station templates already built (the buildings import at x25)
	for _, building in BuildingConfig.Buildings do
		local out = folder(folder(ServerStorage, "BuildingTemplates"), building.Id)
		for tier = 1, 5 do
			local station = out:FindFirstChild("T" .. tier)
			if station then
				local parts = {}
				for _, p in station:GetChildren() do
					if p:IsA("MeshPart") then
						table.insert(parts, p)
					end
				end
				buildFar(building, tier, out, parts, 25)
				local far = out:FindFirstChild("T" .. tier .. "Far")
				if far and tier == 5 and BuildingConfig.DarkTowers and BuildingConfig.DarkTowers[building.Id] then
					say(`{building.Id} T5Far: a dark tower, {styleDarkTower(far, building.Id)} glowing meshes`)
				end
			end
		end
		task.wait()
	end
	return table.concat(report, "\n")
end
for _, building in BuildingConfig.Buildings do
	if ONLY == nil or ONLY == building.Id then
		buildBuilding(building)
	end
end
if ONLY == nil or ONLY == "Tools" then
	for _, list in { UpgradeConfig.Tools, UpgradeConfig.ExclusiveTools } do -- (the 18 tiers, then the exclusive tools: Tool19, Tool20)
		for _, info in list do
			buildTool(info)
			task.wait()
		end
	end
end
return table.concat(report, "\n")
