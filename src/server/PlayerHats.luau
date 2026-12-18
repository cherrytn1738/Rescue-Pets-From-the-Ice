--[[
PlayerHats (server): while the Christmas event is on, every player's avatar wears a Santa hat (docs/GAME_DESIGN.md,
"Christmas event"): a rounder Santa hat than the pets' boxes, about the head's size (SantaHatShape.PlayerPieces),
as an Accessory the server adds, so everyone sees it.
  - It is only ever ADDED. Nothing the avatar wears is removed, hidden or changed: hair (classic and layered), hats,
    faces and every other accessory stay exactly as they are. Never judge an accessory by its AccessoryType alone:
    many hairs are Hat-type accessories.
  - It sits on the head's HatAttachment, sized to the head (EventConfig.Christmas.PlayerHat: R15 and R6, small and
    large heads), lifted and widened onto hair so it sits over it, not inside it.
  - A player it can't sit on well gets none (PlayerHats.Fit's Skip): something that isn't hair already on top of the
    head (a hat, ears, a halo: an accessory that is neither AccessoryType Hair nor attached at a HairAttachment, and is
    worn at the HatAttachment or sits over the head), or hair too tall (SkipRise) or too wide (SkipWidth) to sit on.
  - An accessory arriving or leaving later fits the hat again (or takes it off).
  - Nothing is saved or changed for good: a respawn builds the avatar again, and the hat goes back on.
  - The Settings switch "Santa hats" (what each viewer sees) is PlayerHatsView.client: off, that viewer sees no Santa
    hats.

  PlayerHats.Start()
  PlayerHats.Dress(character, on)          puts the hat on (when it can sit well), or takes it off
  PlayerHats.Fit(character) -> fit?        where it sits: { Head, Attachment (CFrame in the head), HeadWidth, Lift,
                                           Width (the rim's), Skip (why it gets none, or nil) } (nil without a head)
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EventConfig = require(ReplicatedStorage.EventConfig)
local SantaHatShape = require(ReplicatedStorage.SantaHatShape)
local EventService = require(script.Parent.EventService)

local PlayerHats = {}

local EVENT = "Christmas"
local HAT_NAME = "SantaHat"
local SETTINGS = EventConfig.Christmas.PlayerHat

local function isSantaHat(instance: Instance): boolean
	return instance:IsA("Accessory") and instance:GetAttribute("SantaHat") == true
end

-- Hair, whatever its AccessoryType: classic and layered hairs attach at the head's HairAttachment.
local function isHair(accessory: Accessory): boolean
	return accessory.AccessoryType == Enum.AccessoryType.Hair or accessory:FindFirstChild("HairAttachment", true) ~= nil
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
	-- hair: the hat sits on it (lifted by a share of how far the hair rises over the head) and widens to it; anything
	-- else on top of the head (a hat, ears, a halo): no Santa hat, rather than one sitting on or through it
	local top = head.CFrame * attachment
	local rise, hairWidth, anyHair, onTop = 0, 0, false, nil
	for _, accessory in character:GetChildren() do
		if not accessory:IsA("Accessory") or isSantaHat(accessory) then
			continue
		end
		local hair = isHair(accessory)
		anyHair = anyHair or hair
		if not hair and accessory:FindFirstChild("HatAttachment", true) then
			-- (worn at the head's HatAttachment: on top of the head, whatever its box says; an R6 accessory is drawn by
			-- its mesh's scale, so its box can sit below the head's top)
			onTop = onTop or accessory.Name
			continue
		end
		for _, part in accessory:GetDescendants() do
			if part:IsA("BasePart") and part.Transparency < 1 then
				local low, high = Vector3.new(math.huge, math.huge, math.huge), Vector3.new(-math.huge, -math.huge, -math.huge)
				for _, corner in cornersIn(top, part) do
					low, high = low:Min(corner), high:Max(corner)
				end
				local middle = (low + high) / 2
				-- (only what is over the head: not a ponytail or long hair hanging behind, not glasses or a scarf)
				if math.abs(middle.X) < headWidth * 0.75 and math.abs(middle.Z) < headWidth * 0.75 and high.Y > SETTINGS.OnTop * headWidth then
					if hair then
						rise = math.max(rise, high.Y)
						hairWidth = math.max(hairWidth, high.X - low.X, high.Z - low.Z)
					elseif not onTop then
						onTop = accessory.Name
					end
				end
			end
		end
	end
	local skip = nil
	if onTop then
		skip = `already wears {onTop} on top of the head`
	elseif rise > SETTINGS.SkipRise * headWidth then
		skip = string.format("hair too tall (%.2f head widths over the head)", rise / headWidth)
	elseif hairWidth > SETTINGS.SkipWidth * headWidth then
		skip = string.format("hair too wide (%.2f head widths)", hairWidth / headWidth)
	end
	local lift = math.clamp(rise * SETTINGS.HairLift, 0, SETTINGS.MaxLift * headWidth)
	local widen = if rise > headWidth * 0.1 then math.clamp(hairWidth / headWidth, 1, SETTINGS.MaxWiden) else 1
	if anyHair then
		-- (any hair at all: a little up and out, so a fringe never pokes through the rim; an R6 hair is drawn by its
		-- mesh's scale, bigger than the box measured above)
		lift = math.max(lift, SETTINGS.AnyHairLift * headWidth)
		widen = math.max(widen, SETTINGS.AnyHairWiden)
	end
	return {
		Head = head,
		Attachment = attachment,
		HeadWidth = headWidth,
		Lift = lift,
		Width = headWidth * SETTINGS.RimWidth * widen,
		Skip = skip,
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
	-- (only our own hat is ever added or taken off: nothing else on the avatar is touched)
	local current = character:FindFirstChild(HAT_NAME)
	if current and not isSantaHat(current) then
		return -- (something of the avatar's own that happens to be called SantaHat: leave it alone, add nothing)
	end
	if on then
		if current then
			return
		end
		local fit = PlayerHats.Fit(character)
		if not fit or fit.Skip then
			return
		end
		build(fit).Parent = character
	elseif current then
		current:Destroy()
	end
end

local function watchCharacter(player: Player, character: Model)
	-- an accessory arriving or leaving later (the avatar still loading, another script): fit the hat again
	local pending = false
	local function refit(child: Instance)
		if pending or not child:IsA("Accessory") or isSantaHat(child) then
			return
		end
		pending = true
		task.delay(0.5, function()
			pending = false
			if player.Character == character then
				PlayerHats.Dress(character, false)
				PlayerHats.Dress(character, EventService.IsOn(EVENT))
			end
		end)
	end
	character.ChildAdded:Connect(refit)
	character.ChildRemoved:Connect(refit)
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
