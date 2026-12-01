--[[
PlayerHats (server): while the Christmas event is on, every player's avatar wears a Santa hat (docs/GAME_DESIGN.md,
"Christmas event"): a rounder Santa hat than the pets' boxes, about the head's size (SantaHatShape.PlayerPieces),
as an Accessory the server adds, so everyone sees it.
  - It sits on the head's HatAttachment, sized to the head (EventConfig.Christmas.PlayerHat: R15 and R6, small and
    large heads) and lifted and widened onto big hair, so it isn't lost inside it.
  - A hat the avatar already wears (AccessoryType Hat) is hidden while the Santa hat shows (Transparency 1, its own
    value kept in the attribute SantaHatTransparency; its decals, lights and particles too) and comes back when the
    event ends. Hair, faces and every other accessory stay as they are.
  - Nothing is saved or changed for good: a respawn builds the avatar again, and the hat goes back on.
  - The Settings switch "Santa hats" (what each viewer sees) is PlayerHatsView.client: off, that viewer sees no Santa
    hats and everyone's own hats again.

  PlayerHats.Start()
  PlayerHats.Dress(character, on)          puts the hat on (and hides the avatar's own hats), or takes it off (and
                                           shows them again)
  PlayerHats.Fit(character) -> fit?        where it sits: { Head, Attachment (CFrame in the head), HeadWidth, Lift,
                                           Width (the rim's), Hidden (own hats) } (nil without a head)
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EventConfig = require(ReplicatedStorage.EventConfig)
local SantaHatShape = require(ReplicatedStorage.SantaHatShape)
local EventService = require(script.Parent.EventService)

local PlayerHats = {}

local EVENT = "Christmas"
local HAT_NAME = "SantaHat"
local KEPT = "SantaHatTransparency" -- (on a hidden hat's part or decal: its own Transparency)
local KEPT_ON = "SantaHatEnabled" -- (on a hidden hat's light or particles: its own Enabled)
local SETTINGS = EventConfig.Christmas.PlayerHat

local function isSantaHat(instance: Instance): boolean
	return instance:IsA("Accessory") and instance:GetAttribute("SantaHat") == true
end

local function isOwnHat(instance: Instance): boolean
	return instance:IsA("Accessory") and instance.AccessoryType == Enum.AccessoryType.Hat and not isSantaHat(instance)
end

-- Hides an accessory the avatar wears (keeping its own values), or shows it again.
local function hideAccessory(accessory: Accessory, hide: boolean)
	for _, item in accessory:GetDescendants() do
		if item:IsA("BasePart") or item:IsA("Decal") then
			if hide then
				if item:GetAttribute(KEPT) == nil then
					item:SetAttribute(KEPT, item.Transparency)
				end
				item.Transparency = 1
			elseif item:GetAttribute(KEPT) ~= nil then
				item.Transparency = item:GetAttribute(KEPT)
				item:SetAttribute(KEPT, nil)
			end
		elseif item:IsA("Light") or item:IsA("ParticleEmitter") or item:IsA("Fire") or item:IsA("Smoke") or item:IsA("Sparkles") or item:IsA("Trail") or item:IsA("Beam") then
			local object = item :: any
			if hide then
				if item:GetAttribute(KEPT_ON) == nil then
					item:SetAttribute(KEPT_ON, object.Enabled)
				end
				object.Enabled = false
			elseif item:GetAttribute(KEPT_ON) ~= nil then
				object.Enabled = item:GetAttribute(KEPT_ON)
				item:SetAttribute(KEPT_ON, nil)
			end
		end
	end
end

-- A box's corners in another frame (to measure hair against the head).
local function cornersIn(frame: CFrame, part: BasePart): { Vector3 }
	local half = part.Size / 2
	local list = {}
	for _, sx in { -1, 1 } do
		for _, sy in { -1, 1 } do
			for _, sz in { -1, 1 } do
				table.insert(list, frame:PointToObjectSpace(part.CFrame:PointToWorldSpace(half * Vector3.new(sx, sy, sz))))
			end
		end
	end
	return list
end

function PlayerHats.Fit(character: Model)
	local head = character:FindFirstChild("Head")
	if not (head and head:IsA("BasePart")) then
		return nil
	end
	-- the top of the head (its HatAttachment, R15 and R6 alike), and its width from the face's front (heads are about
	-- as wide as deep); without them, from the head's own size (an R6 head's mesh is drawn 1.25 times its 1-stud depth)
	local hatAttachment = head:FindFirstChild("HatAttachment")
	local face = head:FindFirstChild("FaceFrontAttachment")
	local mesh = head:FindFirstChildOfClass("SpecialMesh")
	local attachment = if hatAttachment and hatAttachment:IsA("Attachment") then hatAttachment.CFrame else CFrame.new(0, head.Size.Y / 2, 0)
	local headWidth
	if face and face:IsA("Attachment") and math.abs(face.Position.Z) > 0.1 then
		headWidth = math.abs(face.Position.Z) * 2
	elseif mesh then
		headWidth = head.Size.Z * mesh.Scale.Z
	else
		headWidth = math.min(head.Size.X, head.Size.Z)
	end
	-- big hair: the hat sits on it (lifted by a share of how far the hair rises over the head) and widens to it
	local top = head.CFrame * attachment
	local rise, hairWidth, anyHair = 0, 0, false
	for _, accessory in character:GetChildren() do
		if accessory:IsA("Accessory") and accessory.AccessoryType == Enum.AccessoryType.Hair then
			anyHair = true
			for _, part in accessory:GetDescendants() do
				if part:IsA("BasePart") and part.Transparency < 1 then
					local low, high = Vector3.new(math.huge, math.huge, math.huge), Vector3.new(-math.huge, -math.huge, -math.huge)
					for _, corner in cornersIn(top, part) do
						low, high = low:Min(corner), high:Max(corner)
					end
					local middle = (low + high) / 2
					-- (only hair over the head: not a ponytail or long hair hanging behind)
					if math.abs(middle.X) < headWidth * 0.75 and math.abs(middle.Z) < headWidth * 0.75 then
						rise = math.max(rise, high.Y)
						hairWidth = math.max(hairWidth, high.X - low.X)
					end
				end
			end
		end
	end
	local lift = math.clamp(rise * SETTINGS.HairLift, 0, SETTINGS.MaxLift * headWidth)
	local widen = if rise > headWidth * 0.1 then math.clamp(hairWidth / headWidth, 1, SETTINGS.MaxWiden) else 1
	if anyHair then
		-- (any hair at all: a little up and out, so a fringe never pokes through the rim; an R6 hair is drawn by its
		-- mesh's scale, bigger than the box measured above)
		lift = math.max(lift, SETTINGS.AnyHairLift * headWidth)
		widen = math.max(widen, SETTINGS.AnyHairWiden)
	end
	local hidden = {}
	for _, accessory in character:GetChildren() do
		if isOwnHat(accessory) then
			table.insert(hidden, accessory)
		end
	end
	return {
		Head = head,
		Attachment = attachment,
		HeadWidth = headWidth,
		Lift = lift,
		Width = headWidth * SETTINGS.RimWidth * widen,
		Hidden = hidden,
	}
end

-- The hat as an Accessory: its rim is the Handle, the other pieces welded to it; welded to the head at the fit.
local function build(fit): Accessory
	local accessory = Instance.new("Accessory")
	accessory.Name = HAT_NAME
	accessory:SetAttribute("SantaHat", true)
	-- the hat's origin (the brim's bottom centre) in the head attachment's space: sunk onto the head, lifted onto hair,
	-- leaning back with its tip flopping to one side
	local origin = CFrame.new(0, fit.Lift - fit.HeadWidth * SETTINGS.Sink, 0)
		* CFrame.Angles(math.rad(-SETTINGS.Lean), 0, math.rad(-SETTINGS.Tilt))
	local pieces = SantaHatShape.PlayerPieces(fit.Width)
	local rimFrame = origin * pieces[1][3]
	local headTop = fit.Head.CFrame * fit.Attachment
	local handle
	for index, piece in pieces do
		local part = Instance.new("Part")
		part.Name = if index == 1 then "Handle" else piece[1]
		SantaHatShape.StylePlayer(part, piece[5]) -- (the shape first: a ball's size follows it)
		part.Size = piece[2]
		part.Color = piece[4]
		local frame = origin * piece[3]
		part.CFrame = headTop * frame
		if index == 1 then
			handle = part
			local hatAttachment = Instance.new("Attachment")
			hatAttachment.Name = "HatAttachment"
			hatAttachment.CFrame = rimFrame:Inverse()
			hatAttachment.Parent = part
		else
			local weld = Instance.new("Weld")
			weld.Name = "HatWeld"
			weld.Part0 = handle
			weld.Part1 = part
			weld.C0 = rimFrame:Inverse() * frame
			weld.Parent = part
		end
		part.Parent = accessory
	end
	local weld = Instance.new("Weld")
	weld.Name = "AccessoryWeld"
	weld.Part0 = handle
	weld.Part1 = fit.Head
	weld.C0 = rimFrame:Inverse()
	weld.C1 = fit.Attachment
	weld.Parent = handle
	return accessory
end

function PlayerHats.Dress(character: Model?, on: boolean)
	if not character then
		return
	end
	local current = character:FindFirstChild(HAT_NAME)
	if on then
		if current then
			return
		end
		local fit = PlayerHats.Fit(character)
		if not fit then
			return
		end
		for _, accessory in fit.Hidden do
			hideAccessory(accessory, true)
		end
		build(fit).Parent = character
	else
		if current then
			current:Destroy()
		end
		for _, accessory in character:GetChildren() do
			if isOwnHat(accessory) then
				hideAccessory(accessory, false)
			end
		end
	end
end

local function watchCharacter(player: Player, character: Model)
	-- a hat put on later (another script, a respawned accessory) hides while the Santa hat shows
	character.ChildAdded:Connect(function(child)
		if isOwnHat(child) and character:FindFirstChild(HAT_NAME) then
			task.defer(hideAccessory, child, true)
		end
	end)
	task.spawn(function()
		-- (the avatar's accessories arrive after the character: wait for them, a few seconds at most)
		local waited = 0
		while not player:HasAppearanceLoaded() and waited < 8 do
			waited += task.wait(0.25)
		end
		if player.Character == character then
			PlayerHats.Dress(character, EventService.IsOn(EVENT))
		end
	end)
end

function PlayerHats.Start()
	local function onPlayer(player: Player)
		player.CharacterAdded:Connect(function(character)
			watchCharacter(player, character)
		end)
		if player.Character then
			watchCharacter(player, player.Character)
		end
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
	EventService.OnChanged(function(eventId, on)
		if eventId ~= EVENT then
			return
		end
		for _, player in Players:GetPlayers() do
			PlayerHats.Dress(player.Character, on)
		end
		print(`[Event] Santa hats {if on then "on" else "off"} for {#Players:GetPlayers()} player(s)`)
	end)
end

return PlayerHats
