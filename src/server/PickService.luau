--[[
PickService: the tool every player carries (docs/GAME_DESIGN.md, "Tools": 18 tiers in five families). Server only.

The tool is a Tool named "IceTool", cloned from ServerStorage.ToolTemplates.Tool<tier> (built in Studio by
tools/studio/build_templates.luau with ONLY = "Tools" from the uploaded models) and held in the right hand with its
family's grip (SwingConfig.Families[family].Grip). Once a second it checks that each player holds the tool for their
tier (EconomyRules.ToolTier), so buying a tool, a rebirth, a debug reset or a respawn all end up with the right one.
A tier whose model isn't made yet holds the nearest tool of the same family (or any family), with one warning.
Without any template the player simply holds nothing (the game still plays: taps don't need the tool).

The tool is only a look: tapping stays in TapInput.client (TapBatch), which also plays the swing on each tap
(PickSwing). The Tool's attributes say which it is: Tier, Family, Skin. The tool held is the one the player chose
(PickService.Equip, the EquipTool remote; saved as EquippedTool) while they own it, else their best (EconomyRules.ToolTier);
buying a tool puts it in the hand (EconomyRules.ToolBought). SetTier is the debug menu's "Set tool
tier". The Creature Book's Golden page (all 22 Golden) gives the golden skin: whatever tool you hold, in gold
(attribute Skin "Golden"). The Book's Holiday tab (every holiday creature rescued, CreatureConfig.HolidayBook) gives the
candy-cane skin (Skin "CandyCane": red and white, red stripes wound round the handle), kept forever; with both, the
golden one shows.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local CreatureConfig = require(ReplicatedStorage.CreatureConfig)
local EconomyRules = require(ReplicatedStorage.EconomyRules)
local SwingConfig = require(ReplicatedStorage.SwingConfig)
local UpgradeConfig = require(ReplicatedStorage.UpgradeConfig)
local PlayerData = require(script.Parent.PlayerData)

local PickService = {}

PickService.ToolName = "IceTool"

local CHECK_SECONDS = 1
local warned = {}

local function templateOf(tier: number): Tool?
	local folder = ServerStorage:FindFirstChild("ToolTemplates")
	return folder and folder:FindFirstChild("Tool" .. tier)
end

-- The template for a tier: its own, else the nearest tier of its family that has one, else the nearest of any.
local function template(tier: number): Tool?
	local own = templateOf(tier)
	if own then
		return own
	end
	local look = UpgradeConfig.ToolLook(tier)
	local family = look and look.Family
	local best, bestScore = nil, math.huge
	for _, tool in UpgradeConfig.Tools do
		local found = templateOf(tool.Tier)
		if found then
			local score = math.abs(tool.Tier - tier) + (if tool.Family == family then 0 else 100)
			if score < bestScore then
				best, bestScore = found, score
			end
		end
	end
	if not warned[tier] then
		warned[tier] = true
		warn(`[Tool] no template ToolTemplates.Tool{tier}` .. (if best then `: holding {best.Name} instead` else "") .. " (run tools/studio/build_templates.luau)")
	end
	return best
end

-- The grip: Roblox welds a held tool to the right hand (the RightGrip weld) and usually at the hand's own
-- RightGripAttachment, but not always (a tool equipped while the avatar is still loading has been seen at (0, -0.2, 0),
-- 0.17 studs off). The swings are designed so the tool meets the ice from the strike distance with it on the
-- attachment, so it is put there whenever it isn't.
local function alignGrip(character: Model?)
	local hand = character and character:FindFirstChild("RightHand")
	local attachment = hand and hand:FindFirstChild("RightGripAttachment")
	local weld = hand and hand:FindFirstChild("RightGrip")
	if attachment and weld and weld:IsA("Weld") and weld.C0 ~= attachment.CFrame then
		weld.C0 = attachment.CFrame
	end
end

local function held(player: Player): Tool?
	local character = player.Character
	local tool = character and character:FindFirstChild(PickService.ToolName)
	if tool then
		return tool
	end
	local backpack = player:FindFirstChildOfClass("Backpack")
	return backpack and backpack:FindFirstChild(PickService.ToolName)
end

-- The tool skin the Creature Book gives (the Golden page's PickSkin), or "".
local function skinFor(data): string
	if type(data.BookSeen) ~= "table" then
		return ""
	end
	for _, page in EconomyRules.BookPages(data) do
		if page.Complete and page.Reward.PickSkin then
			return page.Reward.PickSkin
		end
	end
	if CreatureConfig.HolidayBookComplete(data.BookSeen) then
		return CreatureConfig.HolidayBook.PickSkin
	end
	return ""
end

local GOLD = Color3.fromRGB(255, 200, 60)
local GOLD_GLOW = Color3.fromRGB(255, 230, 140)
local CANDY_RED = Color3.fromRGB(226, 36, 52)
local CANDY_WHITE = Color3.fromRGB(252, 248, 244)
local CANDY_GLOW = Color3.fromRGB(255, 170, 185)
local STRIPE_GAP = 0.5 -- studs between the stripes wound round the handle

-- A skin colours the glow itself: the templates' emissive glow (a SurfaceAppearance, build_templates.luau) goes.
local function plainGlow(tool: Tool)
	for _, item in tool:GetDescendants() do
		if item:IsA("SurfaceAppearance") and item.Name == "ToolGlow" then
			item:Destroy()
		end
	end
end

-- The candy-cane skin: the handle candy white with red stripes wound round it, the rest glossy candy red.
local function candyCane(tool: Tool)
	for _, part in tool:GetDescendants() do
		if not part:IsA("BasePart") or part.Name == "Handle" then
			continue
		end
		local isHandle = string.sub(part.Name, -6) == "Handle"
		if part:IsA("MeshPart") then
			part.TextureID = ""
		end
		if string.sub(part.Name, -4) == "Glow" then
			part.Color = CANDY_GLOW
			part.Material = Enum.Material.Neon
			continue
		end
		part.Color = if isHandle then CANDY_WHITE else CANDY_RED
		part.Material = Enum.Material.SmoothPlastic
		part.Reflectance = 0.05
		if isHandle then
			-- (the handle runs along its own Y axis: every tool's does, tools/blender/tools_tiers.py)
			local length = part.Size.Y
			local width = math.max(part.Size.X, part.Size.Z)
			local count = math.max(2, math.floor(length / STRIPE_GAP))
			for index = 1, count do
				local y = -length / 2 + (index - 0.5) * length / count
				local stripe = Instance.new("Part")
				stripe.Name = "CandyStripe"
				stripe.Shape = Enum.PartType.Cylinder
				stripe.Size = Vector3.new(0.14, width + 0.05, width + 0.05)
				stripe.Color = CANDY_RED
				stripe.Material = Enum.Material.SmoothPlastic
				stripe.CanCollide, stripe.CanQuery, stripe.CanTouch, stripe.Massless = false, false, false, true
				stripe.CastShadow = false
				-- (a cylinder's axis is its X: turned to lie along the handle, then tilted so the rings read as a spiral)
				stripe.CFrame = part.CFrame * CFrame.new(0, y, 0) * CFrame.Angles(0, 0, math.rad(90)) * CFrame.Angles(0, math.rad(28), 0)
				local weld = Instance.new("WeldConstraint")
				weld.Part0, weld.Part1 = part, stripe
				weld.Parent = stripe
				stripe.Parent = part
			end
		end
	end
end

local function applySkin(tool: Tool, skin: string)
	if skin == "CandyCane" or skin == "Golden" then
		plainGlow(tool)
	end
	if skin == "CandyCane" then
		candyCane(tool)
		return
	end
	if skin ~= "Golden" then
		return
	end
	for _, part in tool:GetDescendants() do
		if part:IsA("MeshPart") and string.sub(part.Name, -4) == "Glow" then
			part.TextureID = "" -- (a magical tool's glowing pieces stay lit: glowing gold)
			part.Color = GOLD_GLOW
			part.Material = Enum.Material.Neon
		elseif part:IsA("MeshPart") then
			part.TextureID = ""
			part.Color = GOLD
			part.Material = Enum.Material.Foil
		elseif part:IsA("BasePart") then
			part.Color = GOLD
			part.Material = Enum.Material.Foil
		end
	end
end

-- Makes sure the player holds the tool for their tier (and their book's skin).
function PickService.Refresh(player: Player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local data = PlayerData.Edit(player) -- (read only: Get would copy the whole save every second)
	if not humanoid or humanoid.Health <= 0 or not data then
		return
	end
	-- (an exclusive tool held: its own look tier and swing, no skin; it hits like the best tool owned, EconomyRules)
	local exclusive = EconomyRules.HeldExclusive(data)
	local tier = if exclusive then exclusive.Tier else EconomyRules.ToolTier(data)
	local skin = if exclusive then "" else skinFor(data)
	local current = held(player)
	if current and current:GetAttribute("Tier") == tier and (current:GetAttribute("Skin") or "") == skin then
		if current.Parent ~= character then
			humanoid:EquipTool(current) -- always in hand
			task.delay(0.1, alignGrip, character) -- (Roblox makes the weld just after the equip)
		end
		alignGrip(character)
		return
	end
	local source = template(tier)
	if not source then
		return
	end
	if current then
		current:Destroy()
	end
	local info = UpgradeConfig.ToolLook(tier)
	local tool = source:Clone()
	tool.Name = PickService.ToolName
	tool.ToolTip = info.Name
	tool.Grip = SwingConfig.Family(info.Family).Grip -- (the family's grip, whatever the template was built with)
	tool:SetAttribute("Tier", tier)
	tool:SetAttribute("Family", info.Family)
	-- the swing's tier (SwingConfig.Swing): an exclusive tool borrows one (the Twinblade 13's, the Scythe 14's heavy one)
	tool:SetAttribute("SwingTier", info.SwingTier or tier)
	tool:SetAttribute("Exclusive", if exclusive then exclusive.Id else nil)
	tool:SetAttribute("Skin", skin)
	applySkin(tool, skin)
	tool.Parent = player:FindFirstChildOfClass("Backpack") or character
	humanoid:EquipTool(tool)
	task.delay(0.1, alignGrip, character)
end

-- Hold another tool owned this run (the Upgrades window's Tools tab: EquipTool, the tier), or an exclusive tool (its id). The server checks it's a whole
-- tier the player owns, at most one swap every EQUIP_COOLDOWN seconds, then saves the choice (EquippedTool) and swaps
-- the tool in the hand at once. -> { ok, message }
local EQUIP_COOLDOWN = 0.4
local lastEquip = {}
function PickService.Equip(player: Player, tier, skipCooldown: boolean?)
	local now = os.clock()
	if not skipCooldown and lastEquip[player] and now - lastEquip[player] < EQUIP_COOLDOWN then
		return { ok = false, message = "Slow down a little." }
	end
	lastEquip[player] = now
	local data = PlayerData.Edit(player)
	if not data then
		return { ok = false, message = "Your data isn't ready yet." }
	end
	-- an exclusive tool, by its id (the Tools tab's Exclusive section)
	if type(tier) == "string" then
		local ok, reason = EconomyRules.CanEquipExclusive(data, tier)
		if not ok then
			return { ok = false, message = reason }
		end
		data.EquippedExclusive = tier
		PlayerData.Publish(player)
		PlayerData.MarkImportant(player)
		PickService.Refresh(player)
		return { ok = true, message = UpgradeConfig.ExclusiveById[tier].Name .. " in hand!" }
	end
	local ok, reason = EconomyRules.CanEquipTool(data, tier)
	if not ok then
		return { ok = false, message = reason }
	end
	data.EquippedTool = tier
	data.EquippedExclusive = nil -- (a tier chosen: the exclusive tool goes back on the shelf)
	PlayerData.Publish(player)
	PlayerData.MarkImportant(player)
	PickService.Refresh(player)
	return { ok = true, message = UpgradeConfig.Tools[tier].Name .. " in hand!" }
end

-- Debug: the player owns exactly the tool tiers up to `tier` (the Tool<n> upgrades; other upgrades stay), and holds
-- that tool at once. Returns whether it changed anything.
function PickService.SetTier(player: Player, tier: number): boolean
	local data = PlayerData.Edit(player)
	if not data or type(tier) ~= "number" or tier < 1 or tier > #UpgradeConfig.Tools or tier % 1 ~= 0 then
		return false
	end
	local kept = {}
	for _, id in data.Upgrades do
		if not string.match(id, "^Tool%d+$") then
			table.insert(kept, id)
		end
	end
	for n = 2, tier do
		table.insert(kept, "Tool" .. n)
	end
	data.EquippedTool = nil -- (the best of them in hand)
	data.EquippedExclusive = nil
	table.clear(data.Upgrades) -- (in place: other systems hold this table)
	for _, id in kept do
		table.insert(data.Upgrades, id)
	end
	PlayerData.Publish(player)
	PlayerData.MarkImportant(player)
	PickService.Refresh(player)
	return true
end

function PickService.Start()
	ReplicatedStorage:WaitForChild("EquipTool").OnServerInvoke = function(player, tier)
		return PickService.Equip(player, tier)
	end
	Players.PlayerRemoving:Connect(function(player)
		lastEquip[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(CHECK_SECONDS)
			for _, player in Players:GetPlayers() do
				task.spawn(PickService.Refresh, player)
			end
		end
	end)
end

return PickService
