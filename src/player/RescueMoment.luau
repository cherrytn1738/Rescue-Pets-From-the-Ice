--[[
RescueMoment (client): your own rescue (docs/GAME_DESIGN.md, "The rescue moment"). The shatter itself
plays for everyone (IceBlocks); for the owner the creature then shakes off the frost, a banner shows its
rarity, it changes from its size in the ice to pet size (a small pet shrinks; a Mythic, 15 studs, grows out of
its block) and runs to you. The server already gave the
pet (PetService); this is the show. New layers get their banner and the ground shakes.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CreatureConfig = require(ReplicatedStorage.CreatureConfig)
local EconomyRules = require(ReplicatedStorage.EconomyRules)
local IceLooks = require(ReplicatedStorage.IceLooks)
local NumberFormat = require(ReplicatedStorage.NumberFormat)
local PetLooks = require(ReplicatedStorage.Pets.PetLooks)
local UIKit = require(ReplicatedStorage.UIKit)
local Banners = require(script.Parent.Banners)
local ClientState = require(script.Parent.ClientState)
local Effects = require(script.Parent.Effects)
local IceBlocks = require(script.Parent.IceBlocks)
local PetFade = require(script.Parent.PetFade)
local RescueReveal = require(script.Parent.RescueReveal)
local RevealConfig = require(ReplicatedStorage.RevealConfig)
local RevealRules = require(ReplicatedStorage.RevealRules)
local SantaHat = require(script.Parent.SantaHat)

local RescueMoment = {}

local player = Players.LocalPlayer

local function frostPuff(position: Vector3)
	for _ = 1, Effects.Count(10) do
		Effects.Debris({
			Size = Vector3.one * (0.4 + math.random() * 0.5),
			CFrame = CFrame.new(position + Vector3.new((math.random() - 0.5) * 3, math.random() * 3, (math.random() - 0.5) * 3)),
			Color = Color3.fromRGB(240, 250, 255),
			Material = Enum.Material.Snow,
			Velocity = Vector3.new((math.random() - 0.5) * 8, 6 + math.random() * 6, (math.random() - 0.5) * 8),
			Life = 0.9,
		})
	end
end

-- The reveal's "1 in X" over the creature (RescueReveal: the server's number, a small clover when luck raised it): it
-- pops up with a bounce in the rarity's colour, stays, then fades. A screen label that follows the creature's upper
-- body every frame (a creature the size of the ice put a label above its head off the top of the screen), kept below
-- the block bar and on screen, sized with the HUD and never under RevealConfig.MinTextPixels.
local labelScreen = nil
local function oneInLabel(model: Model, label, seconds: number)
	if not label or not label.OneIn then
		return
	end
	if not labelScreen or not labelScreen.Parent then
		labelScreen = Instance.new("ScreenGui")
		labelScreen.Name = "RevealLabel"
		labelScreen.ResetOnSpawn = false
		labelScreen.IgnoreGuiInset = true
		labelScreen.DisplayOrder = 25 -- (under the banners: they wait for the reveal anyway)
		labelScreen.Parent = player:WaitForChild("PlayerGui")
	end
	local size = label.Size or 3.4
	local hud = UIKit.HudScale()
	local width, height = math.floor(64 * size * hud), math.floor(16 * size * hud)
	height = math.max(height, RevealConfig.MinTextPixels + 8)
	local row = Instance.new("Frame")
	row.Name = "OneIn"
	row.BackgroundTransparency = 1
	row.AnchorPoint = Vector2.new(0.5, 0.5)
	row.Size = UDim2.fromOffset(math.max(width, height * 4), height)
	row.Parent = labelScreen
	local scale = Instance.new("UIScale")
	scale.Scale = 0
	scale.Parent = row
	local colour = IceLooks.RarityColors[label.Rarity] or Color3.new(1, 1, 1)
	local text = UIKit.Label(row, "Text", RevealRules.Format(label.OneIn), 96, colour)
	text.TextXAlignment = Enum.TextXAlignment.Center
	text.TextScaled = true
	text.Size = if label.Lucky then UDim2.new(0.82, 0, 1, 0) else UDim2.fromScale(1, 1)
	local limit = Instance.new("UITextSizeConstraint")
	limit.MinTextSize, limit.MaxTextSize = RevealConfig.MinTextPixels, 96
	limit.Parent = text
	if label.Lucky then
		local clover = Instance.new("ImageLabel")
		clover.Name = "Clover"
		clover.BackgroundTransparency = 1
		clover.Image = UIKit.IconImage("Luck") or ""
		clover.ScaleType = Enum.ScaleType.Fit
		clover.AnchorPoint = Vector2.new(1, 0.5)
		clover.Position, clover.Size = UDim2.fromScale(1, 0.5), UDim2.fromScale(0.18, 1)
		clover.Parent = row
	end
	local started = os.clock()
	local connection
	connection = RunService.RenderStepped:Connect(function()
		local t = os.clock() - started
		if not model.Parent or t > seconds + 0.4 then
			connection:Disconnect()
			row:Destroy()
			return
		end
		-- over the creature's upper body (it grows out of the ice, then shrinks to pet size), on screen, below the bar
		local camera = Workspace.CurrentCamera
		local frame, extents = model:GetBoundingBox()
		local point, inFront = camera:WorldToViewportPoint(frame.Position + Vector3.new(0, extents.Y * 0.2 + t * 0.25, 0))
		local viewport = camera.ViewportSize
		-- (never over the block bar or the chips under it)
		local hud = player.PlayerGui:FindFirstChild("HUD")
		local chips = hud and hud:FindFirstChild("Chips", true)
		local below = if chips and chips:IsA("GuiObject") then chips.AbsolutePosition.Y + chips.AbsoluteSize.Y else viewport.Y * 0.2
		if hud and chips and not (hud :: ScreenGui).IgnoreGuiInset then
			below += game:GetService("GuiService"):GetGuiInset().Y -- (this label's screen ignores the top bar's inset)
		end
		local top = math.max(viewport.Y * 0.2, below + 4) + row.AbsoluteSize.Y / 2
		row.Visible = inFront
		row.Position = UDim2.fromOffset(math.clamp(point.X, row.AbsoluteSize.X / 2, viewport.X - row.AbsoluteSize.X / 2),
			math.clamp(point.Y, top, viewport.Y * 0.8))
		-- a bounce in (overshoot, settle), a fade at the end
		local pop = math.clamp(t / 0.35, 0, 1)
		scale.Scale = if pop < 1 then 1.25 * math.sin(pop * math.pi * 0.5) else 1 + 0.25 * math.exp(-(t - 0.35) * 9) * math.cos((t - 0.35) * 24)
		local fade = math.clamp((t - seconds) / 0.4, 0, 1)
		text.TextTransparency = fade
		text.Outline.Transparency = fade
	end)
end

local function play(creatureId: string, view)
	local data = PetLooks.Data(creatureId)
	if not data then
		return
	end
	-- the reveal (RescueReveal): "1 in X" over it, and it stays at the block until the cutscene ends
	local label = RescueReveal.LabelFor(creatureId)
	local stay = if label then math.max(0, label.HoldSeconds - 1.1) else 0
	local start = view.base * CFrame.new(0, 0.2, 0)
	local model = PetLooks.Build(creatureId, start, "Normal")
	if not model then
		return
	end
	local extents = model:GetExtentsSize()
	local petHeight = extents.Y
	-- (a pet wider than a few studs stops beside you: half its width and a bit)
	local beside = if math.max(extents.X, extents.Z) > 4 then math.max(extents.X, extents.Z) / 2 + 2.5 else 0
	local baseScale = model:GetScale() -- (its follow size; ScaleTo is absolute: a big pet is built already scaled)
	local bigScale = baseScale * (view.block.Size.Y * IceLooks.SilhouetteShare) / math.max(petHeight, 0.5)
	if SantaHat.Wanted() then
		SantaHat.Wear(model, creatureId) -- (the Christmas event; before the scaling, which carries the hat with it)
	end
	model:ScaleTo(bigScale)
	model.Parent = Effects.Folder()
	local animator = PetLooks.Animator(model, creatureId) -- (clips, or a big pet's motion)
	if animator then
		animator:Play("Cheer", true, 0.1)
	end
	frostPuff(start.Position + Vector3.new(0, 2, 0)) -- (the jingle plays with the shatter: IceBlocks)
	-- confetti in the rarity colour (and white), falling over the mound
	local creature = CreatureConfig.Get(creatureId)
	local colour = creature and IceLooks.RarityColors[creature.Rarity] or Color3.new(1, 1, 1)
	for i = 1, Effects.Count(IceLooks.Confetti) do
		task.delay(i * 0.01, function()
			Effects.Debris({
				Size = Vector3.new(0.5, 0.06, 0.3),
				CFrame = CFrame.new(start.Position + Vector3.new((math.random() - 0.5) * 6, 6 + math.random() * 4, (math.random() - 0.5) * 6))
					* CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6),
				Color = if i % 3 == 0 then Color3.new(1, 1, 1) else colour,
				Material = Enum.Material.SmoothPlastic,
				Velocity = Vector3.new((math.random() - 0.5) * 30, 20 + math.random() * 18, (math.random() - 0.5) * 30),
				Life = 2.4,
			})
		end)
	end

	if label then
		oneInLabel(model, label, math.max(RevealConfig.LabelSeconds, label.HoldSeconds))
	end
	local t0 = os.clock()
	local parts = PetFade.Parts(model)
	local fade, shown = 0, nil
	local connection
	connection = RunService.RenderStepped:Connect(function(dt)
		local t = os.clock() - t0
		if not model.Parent then
			connection:Disconnect()
			return
		end
		if animator then
			pcall(animator.Step, animator, dt)
		end
		-- never in your face: gone near the camera, see-through across your view of you (PetFade)
		PetFade.Frame(Workspace.CurrentCamera)
		local centre, radius = PetFade.Sphere(model)
		local want = PetFade.Want(parts, centre, radius, "NotIce")
		fade = if want >= 1 then 1 else fade + (want - fade) * math.min(1, dt * (if want > fade then 40 else 8))
		shown = PetFade.Set(parts, fade, shown)
		if t < 1.1 then
			-- shake off the frost, then shrink (or grow, a giant) to pet size
			local shrink = math.clamp((t - 0.35) / 0.6, 0, 1)
			local scale = bigScale + (baseScale - bigScale) * (1 - (1 - shrink) ^ 2)
			if math.abs(model:GetScale() - scale) > 1e-3 then
				model:ScaleTo(scale)
			end
			local shiver = if t < 0.4 then CFrame.Angles(0, 0, math.rad(math.sin(t * 60) * 6)) else CFrame.identity
			-- a hop out with a squash and a bounce (a smaller hop each time)
			local hop = math.abs(math.sin(t * math.pi / 0.42)) * 1.6 * (1 - t / 1.1)
			model:PivotTo(start * CFrame.new(0, hop, 0) * shiver)
		elseif t < 1.1 + stay then
			-- (the reveal still showing: it stays by the block, cheering)
			if model:GetScale() ~= baseScale then
				model:ScaleTo(baseScale)
			end
			model:PivotTo(start)
		elseif t < 3.0 + stay then
			-- run to the player
			if model:GetScale() ~= baseScale then
				model:ScaleTo(baseScale)
			end
			if animator and (animator.Name or animator.Clip) ~= "Hop" then
				animator:Play("Hop", true, 0.15)
			end
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			local target = if root then root.Position - Vector3.new(0, 2.9, 0) else start.Position
			local here = model:GetPivot().Position
			if root and beside > 0 then
				-- a big pet runs to your side (the side it's already on, seen from your camera), never onto you
				local right = Workspace.CurrentCamera.CFrame.RightVector
				right = Vector3.new(right.X, 0, right.Z).Unit
				local side = if (here - root.Position):Dot(right) < 0 then -1 else 1
				target += right * side * beside
			end
			local toward = target - here
			local flat = Vector3.new(toward.X, 0, toward.Z)
			local step = math.min(flat.Magnitude, 26 * dt)
			if flat.Magnitude > 3 then
				local nextPos = here + flat.Unit * step
				local y = here.Y + (target.Y - here.Y) * math.min(1, dt * 4)
				model:PivotTo(CFrame.lookAt(Vector3.new(nextPos.X, y, nextPos.Z), Vector3.new(target.X, y, target.Z)))
			end
		else
			frostPuff(model:GetPivot().Position)
			model:Destroy()
			connection:Disconnect()
		end
	end)
end

function RescueMoment.Start()
	local pendingCreature = nil
	ClientState.Event("Rescue", function(payload)
		local creature = CreatureConfig.Get(payload.CreatureId)
		if not creature then
			return
		end
		-- the rescue banner: smaller, the creature's picture, the breaking bonus first and the crystals as a smaller second
		-- line; never over an open window (it waits, or becomes a toast)
		local color = IceLooks.RarityColors[creature.Rarity]
		local bonus = math.floor(EconomyRules.PetBonusOf({ CreatureId = creature.Id }) * 100 + 0.5)
		local subtitle = `{string.upper(creature.Rarity)}  ·  +{NumberFormat.Short(payload.Burst or 0)} crystals`
		if payload.First then
			subtitle = "NEW!  " .. subtitle
		end
		local headline = `{creature.Name} rescued! +{bonus}% breaking`
		Banners.Big(headline, subtitle, color, 2.8, nil, {
			Small = true,
			Image = UIKit.IconImage("Creature_" .. creature.Id),
			WaitForWindows = true,
			ToastText = headline,
		})
		if payload.InventoryFull or payload.OverLimit then
			Banners.Toast(`Too many pets (over {CreatureConfig.Pets.InventorySize})! Delete some in PETS.`, Color3.fromRGB(255, 120, 120))
		end
		pendingCreature = payload.CreatureId
	end)
	IceBlocks.OnShatter(function(plotIndex, creatureId, view)
		if plotIndex == player:GetAttribute("PlotIndex") and creatureId then
			play(creatureId, view)
		end
	end)
	ClientState.Event("NewLayer", function(payload)
		Banners.Big(`Layer {payload.Layer}: {payload.Name}`, "Rarer creatures ahead", Color3.fromRGB(150, 225, 255), 3)
		Effects.Shake(1.1, 1.2)
		Effects.Dip(1.6, 1.4) -- the camera dips as the ground shakes
		Effects.Sound("NewLayer")
	end)
	-- a Server Frost Rush (a Robux product): everyone sees who started it
	ClientState.Event("ServerRush", function(payload)
		if type(payload) ~= "table" then
			return
		end
		local by = tostring(payload.By or "Someone")
		local text = if payload.Extended then `{by} added {payload.Minutes} minutes to the Server Frost Rush!` else `{by} started it: x{payload.Multiplier} crystals for everyone for {payload.Minutes} minutes!`
		Banners.Big("SERVER FROST RUSH!", text, Color3.fromRGB(140, 230, 255), 4)
		Effects.Sound("GoldenSparkle")
	end)
	-- Server Luck (a Robux product): everyone sees who started it, with the clover
	ClientState.Event("ServerLuck", function(payload)
		if type(payload) ~= "table" then
			return
		end
		local by = tostring(payload.By or "Someone")
		local percent = math.floor((tonumber(payload.Bonus) or 1) * 100 + 0.5)
		local text = if payload.Extended then `{by} added {payload.Minutes} minutes to Server Luck!` else `{by} started it: +{percent}% luck for everyone for {payload.Minutes} minutes!`
		Banners.Big("SERVER LUCK!", text, Color3.fromRGB(130, 245, 140), 4, nil, { Image = UIKit.IconImage("Luck"), WaitForWindows = true })
		Effects.Sound("GoldenSparkle")
	end)
	ClientState.Event("Notice", function(payload)
		Banners.Toast(payload.Text, if payload.Error then Color3.fromRGB(255, 120, 120) else Color3.fromRGB(200, 240, 255))
	end)
	-- a full inventory made room for a new pet (PetService): both pictures, the old one and the new one
	ClientState.Event("MadeRoom", function(payload)
		local removed, added = CreatureConfig.Get(payload.Removed), CreatureConfig.Get(payload.Added)
		if not removed or not added then
			return
		end
		local addedName = (if payload.Golden then "Golden " else "") .. added.Name
		task.wait(0.3) -- (the server sends it just before "Rescue": the rescue banner first, the toast waits for it)
		Banners.Toast(`Made room: {removed.Name} → {addedName}`, Color3.fromRGB(200, 240, 255), {
			"Made room:",
			{ Image = UIKit.IconImage("Creature_" .. removed.Id) },
			`{removed.Name} →`,
			{ Image = UIKit.IconImage("Creature_" .. added.Id) },
			addedName,
		})
	end)
	ClientState.Event("Announce", function(payload)
		Banners.Toast(payload.Text, IceLooks.RarityColors[payload.Rarity])
	end)
	return pendingCreature
end

return RescueMoment
