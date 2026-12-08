--[[
Spotlight (client): the tutorial's highlight. The whole screen, HUD and windows included, goes dark (black at
UITheme.Spotlight.Darkness) except a cut-out with slightly rounded corners and a soft pulsing glow round what the
player should click. The step's short instruction is a small panel card with the step's picture, beside the cut-out
(clear of PLOT and the HUD's top centre), and the ice arrow between them points at what to press, bobbing (its look:
store-assets/visual-review/ui-redesign/tutorial/SPEC.md). It fades in and out (FadeSeconds) when the target or step
changes.
  Spotlight.Show(target, text, picture?)
                                target: a GuiObject (a menu button, a card, a buy button), a BasePart in the world
                                (its box is followed on screen as the camera moves), or nil (no cut-out: the dark
                                layer goes and only the card shows, under the HUD's top centre). picture: a
                                UITheme.Icons key for the card, or nil.
  Spotlight.Hide()              nothing shown.
  Spotlight.AllowsTap(point)    false while a world target is lit and `point` (a click or touch, GUI coordinates)
                                is outside its cut-out (TapInput: only the lit block can be tapped).
Only the lit thing can be clicked: while a cut-out shows, every other button on the game's own screens (UIKit.Screen)
is made non-interactable (Interactable off; put back when the spotlight moves or goes). Roblox's touch controls
(the jump button) and the F2 debug and F3 admin windows are never touched.
The dark layer itself takes no input, so walking, jumping, the thumbstick and turning the camera all still work.
With a gamepad the lit button is selected.
]]
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local ShowcaseKit = require(ReplicatedStorage.ShowcaseKit)
local UIKit = require(ReplicatedStorage.UIKit)
local UITheme = require(ReplicatedStorage.UITheme)

local Spotlight = {}

local LOOK = UITheme.Spotlight
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local gui, root = UIKit.Screen("Tutorial", LOOK.DisplayOrder)
gui:SetAttribute("Spotlight", true)

local hole = Instance.new("Frame") -- the cut-out: its huge stroke is the dark layer round it
hole.Name = "Hole"
hole.BackgroundTransparency = 1
hole.Visible = false
hole.Parent = root
UIKit.Corner(hole, LOOK.Corner)
local dark = Instance.new("UIStroke")
dark.Name = "Dark"
dark.Color = Color3.new(0, 0, 0)
dark.Thickness = 4000 -- (reaches past any screen edge)
dark.Transparency = 1
dark.Parent = hole

local function glowRing(name: string, grow: number, thickness: number): UIStroke
	local ring = Instance.new("Frame")
	ring.Name = name
	ring.BackgroundTransparency = 1
	ring.Position = UDim2.fromOffset(-grow, -grow)
	ring.Size = UDim2.new(1, grow * 2, 1, grow * 2)
	ring.Parent = hole
	UIKit.Corner(ring, LOOK.Corner + grow)
	local stroke = Instance.new("UIStroke")
	stroke.Color = LOOK.Glow
	stroke.Thickness = thickness
	stroke.Transparency = 1
	stroke.Parent = ring
	return stroke
end
local glowInner = glowRing("Glow", 2, LOOK.GlowWidths[1])
local glowOuter = glowRing("GlowSoft", 4 + LOOK.GlowWidths[2] / 2, LOOK.GlowWidths[2])

-- The instruction: a small panel card (the windows' panel: navy, outline, lip) with the step's picture and the
-- words, in the new HUD's px. A CanvasGroup, so the whole card fades as one.
local BUBBLE, ARROW = LOOK.Bubble, LOOK.Arrow
local card = Instance.new("CanvasGroup")
card.Name = "Bubble"
card.BackgroundTransparency = 1
card.GroupTransparency = 1
card.Visible = false
card.ZIndex = 3
card.Parent = root
local cardScale = Instance.new("UIScale")
cardScale.Parent = card
local cardPanel, cardBox = ShowcaseKit.PanelBox(card, "Panel")
cardPanel.Size = UDim2.fromScale(1, 1)
local cardPicture = ShowcaseKit.Picture(cardBox, "Picture", nil)
cardPicture.Size = UDim2.fromOffset(BUBBLE.Picture, BUBBLE.Picture)
cardPicture.ZIndex = 4
local bubble = UIKit.Label(cardBox, "Text", "", BUBBLE.TextSize, Color3.new(1, 1, 1), true)
bubble.TextXAlignment = Enum.TextXAlignment.Left
bubble.TextYAlignment = Enum.TextYAlignment.Center
bubble.Outline.Color, bubble.Outline.Thickness = UITheme.Panel.Colours.Outline, BUBBLE.TextOutline
bubble.ZIndex = 4

-- The pointer: the ice arrow between the card and the cut-out, turned to point at the cut-out, bobbing toward it.
local arrow = ShowcaseKit.Picture(root, "Arrow", "ArrowRight")
arrow.ImageTransparency = 1
arrow.Visible = false
arrow.ZIndex = 3

local target: Instance? = nil
local text = ""
local picture: string? = nil
local shown = 0 -- 0..1: the fade
local fadeTween: Tween? = nil
local fade = Instance.new("NumberValue")
local holeRect: Rect? = nil -- the cut-out on screen (GUI coordinates) while a target is lit and visible
local disabled = {} -- [button] = true: buttons we made non-interactable
local locked = false -- whether the other buttons are locked now
local selectedFor: Instance? = nil

local function fadeTo(value: number)
	if fadeTween then
		fadeTween:Cancel()
	end
	fadeTween = TweenService:Create(fade, TweenInfo.new(LOOK.FadeSeconds, Enum.EasingStyle.Quad), { Value = value })
	fadeTween:Play()
end

-- Buttons ----------------------------------------------------------------------------------------------------

-- Only the game's own screens (UIKit.Screen marks them) are locked: never Roblox's touch controls (the jump
-- button), the F2/F3 tool windows or the spotlight itself.
local function ownGuiSkipped(screenGui: ScreenGui?): boolean
	return not screenGui or screenGui:GetAttribute("UIKitScreen") ~= true or screenGui:GetAttribute("Spotlight") == true
end

local function shouldDisable(button: Instance): boolean
	if not button:IsA("GuiButton") then
		return false
	end
	if target and target:IsA("GuiObject") and (button == target or button:IsDescendantOf(target) or target:IsDescendantOf(button)) then
		return false
	end
	return not ownGuiSkipped(button:FindFirstAncestorWhichIsA("ScreenGui"))
end

local function restoreAll()
	for button in disabled do
		if button.Parent then
			button.Interactable = true
		end
	end
	table.clear(disabled)
end

local function disableOthers()
	for button in disabled do
		if not shouldDisable(button) and button.Parent then
			button.Interactable = true
			disabled[button] = nil
		end
	end
	for _, item in playerGui:GetDescendants() do
		if not disabled[item] and shouldDisable(item) and item.Interactable then
			item.Interactable = false
			disabled[item] = true
		end
	end
end

playerGui.DescendantAdded:Connect(function(item)
	if locked and target and not disabled[item] and shouldDisable(item) and item.Interactable then
		item.Interactable = false
		disabled[item] = true
	end
end)

-- Where things are -------------------------------------------------------------------------------------------

local function shownOnScreen(object: GuiObject): boolean
	local node: Instance? = object
	while node and not node:IsA("ScreenGui") do
		if node:IsA("GuiObject") and not node.Visible then
			return false
		end
		node = node.Parent
	end
	return node ~= nil and (node :: ScreenGui).Enabled and object.AbsoluteSize.X > 2
end

-- The target's box on screen, in this GUI's coordinates (nil: not on screen now).
local function targetRect(): Rect?
	if not target or not target.Parent then
		return nil
	end
	if target:IsA("GuiObject") then
		if not shownOnScreen(target) then
			return nil
		end
		local at, size = target.AbsolutePosition - root.AbsolutePosition, target.AbsoluteSize
		return Rect.new(at.X - LOOK.Padding, at.Y - LOOK.Padding, at.X + size.X + LOOK.Padding, at.Y + size.Y + LOOK.Padding)
	elseif target:IsA("BasePart") then
		local camera = Workspace.CurrentCamera
		local cf, half = target.CFrame, target.Size / 2
		local low, high = Vector2.new(math.huge, math.huge), Vector2.new(-math.huge, -math.huge)
		for _, x in { -1, 1 } do
			for _, y in { -1, 1 } do
				for _, z in { -1, 1 } do
					local point, inFront = camera:WorldToScreenPoint(cf:PointToWorldSpace(half * Vector3.new(x, y, z)))
					if point.Z <= 0 then
						return nil -- (behind the camera)
					end
					local p = Vector2.new(point.X, point.Y) - root.AbsolutePosition
					low, high = low:Min(p), high:Max(p)
				end
			end
		end
		local screen = UIKit.ScreenSize()
		if high.X < 0 or high.Y < 0 or low.X > screen.X or low.Y > screen.Y then
			return nil
		end
		local pad = LOOK.Padding * 1.5
		return Rect.new(low.X - pad, low.Y - pad, high.X + pad, high.Y + pad)
	end
	return nil
end

-- Puts the card next to the cut-out and the arrow between them. The card is measured only when its words, picture
-- or the screen change (resizing a label every frame to measure it kept it from drawing).
local measured = { key = "", width = 0, height = 0, scale = 1 }

local function overlaps(a: Rect, b: Rect?): boolean
	return b ~= nil and a.Min.X < b.Max.X and a.Max.X > b.Min.X and a.Min.Y < b.Max.Y and a.Max.Y > b.Min.Y
end

-- A HUD element's box on screen in this GUI's coordinates (nil: not shown).
local function hudRect(names: { string }, recursive: boolean): Rect?
	local hud = playerGui:FindFirstChild("HUD")
	local hudRoot = hud and hud:FindFirstChild("Root")
	if not (hud and hud:IsA("ScreenGui") and hud.Enabled and hudRoot) then
		return nil
	end
	local low, high = nil, nil
	for _, name in names do
		local item = hudRoot:FindFirstChild(name, recursive)
		if item and item:IsA("GuiObject") and item.Visible and item.AbsoluteSize.X > 0 and item.AbsoluteSize.Y > 0 then
			local at = item.AbsolutePosition - root.AbsolutePosition
			low = if low then low:Min(at) else at
			high = if high then high:Max(at + item.AbsoluteSize) else at + item.AbsoluteSize
		end
	end
	return if low and high then Rect.new(low, high) else nil
end

-- Sizes the card for the current words and picture (in units, under its UIScale: the new HUD's px).
local function measureCard(screen: Vector2, margin: number)
	local scale = UIKit.HudPx()
	local key = `{text}|{picture}|{screen.X}|{scale}`
	if key == measured.key then
		return
	end
	local pictureRoom = if picture then BUBBLE.Picture + BUBBLE.Gap else 0
	local room = math.min(BUBBLE.TextWidth, (screen.X - margin * 2) / scale - BUBBLE.PadX * 2 - pictureRoom - 8)
	local bounds = TextService:GetTextSize(text, BUBBLE.TextSize, bubble.Font, Vector2.new(math.max(room, 60), 1e4))
	local wordsWidth = math.ceil(bounds.X) + 8 -- (a little spare: drawn smaller, a line wraps at a slightly other spot)
	local inner = math.max(if picture then BUBBLE.Picture else 0, bounds.Y + 4)
	local width = BUBBLE.PadX * 2 + pictureRoom + wordsWidth
	local height = inner + BUBBLE.PadY * 2 + UITheme.Panel.Lip
	ShowcaseKit.SetPicture(cardPicture, picture)
	cardPicture.Position = UDim2.fromOffset(BUBBLE.PadX + BUBBLE.Picture / 2, (height - UITheme.Panel.Lip) / 2)
	bubble.Position = UDim2.fromOffset(BUBBLE.PadX + pictureRoom, BUBBLE.PadY)
	bubble.Size = UDim2.fromOffset(wordsWidth, inner)
	card.Size = UDim2.fromOffset(width, height)
	cardScale.Scale = scale
	measured = { key = key, width = width * scale, height = height * scale, scale = scale }
end

-- Where the card goes: the first of these spots that is on the screen, clear of the cut-out (with room for the
-- arrow), of PLOT and of the HUD's top centre (the block bar, the "Too many pets!" pill, the chips):
--   beside a target near the left or right edge (the menu, a window's edge), into the screen;
--   below it; below it but to one side of PLOT; beside it, toward the screen's middle; above it; its other side.
-- Beside a tile at the top of a phone's menu, the card goes down under the HUD's top centre.
local function cardSpot(rect: Rect, screen: Vector2, margin: number, width: number, height: number): Vector2
	local gap = (ARROW.Size + ARROW.Gap * 2 + ARROW.Bob) * measured.scale
	local plot = hudRect({ "PlotHolder" }, true)
	local band = hudRect({ "BlockBar", "PetsWarning", "Chips" }, false)
	if band and band.Max.Y > screen.Y * 0.45 then
		band = nil -- (not the top centre: never in the way)
	end
	local keepOut = Rect.new(rect.Min.X - gap + 2, rect.Min.Y - gap + 2, rect.Max.X + gap - 2, rect.Max.Y + gap - 2)
	local function clampX(x: number): number
		return math.clamp(x, margin, math.max(margin, screen.X - margin - width))
	end
	local function clampY(y: number, x: number): number
		y = math.clamp(y, margin, math.max(margin, screen.Y - margin - height))
		if band and overlaps(Rect.new(x, y, x + width, y + height), band) and band.Max.Y + 8 + height <= screen.Y - margin then
			y = math.max(y, band.Max.Y + 8) -- (under the HUD's top centre, still beside the target)
		end
		return y
	end
	local function free(spot: Vector2): boolean
		local box = Rect.new(spot.X, spot.Y, spot.X + width, spot.Y + height)
		return box.Min.X >= margin - 0.5 and box.Min.Y >= margin - 0.5 and box.Max.X <= screen.X - margin + 0.5
			and box.Max.Y <= screen.Y - margin + 0.5 and not overlaps(box, keepOut) and not overlaps(box, plot)
			and not overlaps(box, band)
	end
	local middle = (rect.Min.X + rect.Max.X) / 2
	local centreX = middle - width / 2
	local centreY = (rect.Min.Y + rect.Max.Y) / 2 - height / 2
	local right = Vector2.new(rect.Max.X + gap, clampY(centreY, rect.Max.X + gap))
	local left = Vector2.new(rect.Min.X - gap - width, clampY(centreY, rect.Min.X - gap - width))
	local below = rect.Max.Y + gap
	local spots = {}
	if middle < screen.X * 0.18 then
		table.insert(spots, right)
	elseif middle > screen.X * 0.82 then
		table.insert(spots, left)
	end
	table.insert(spots, Vector2.new(clampX(centreX), below))
	if plot then
		table.insert(spots, Vector2.new(clampX(plot.Max.X + 8), below))
		table.insert(spots, Vector2.new(clampX(plot.Min.X - 8 - width), below))
	end
	local inward, outward = right, left
	if middle > screen.X / 2 then
		inward, outward = left, right
	end
	table.insert(spots, inward)
	table.insert(spots, Vector2.new(clampX(centreX), rect.Min.Y - gap - height))
	table.insert(spots, outward)
	for _, spot in spots do
		if free(spot) then
			return spot
		end
	end
	return Vector2.new(clampX(centreX), clampY(below, clampX(centreX))) -- (nowhere clear: below it, kept on the screen)
end

local function placeBubble(rect: Rect?)
	local screen = UIKit.ScreenSize()
	local margin = 12
	measureCard(screen, margin)
	local width, height = measured.width, measured.height
	if not rect then
		-- nothing lit: the card alone, under the HUD's top centre
		local band = hudRect({ "BlockBar", "PetsWarning", "Chips" }, false)
		local top = if band and band.Max.Y < screen.Y * 0.45 then band.Max.Y + 10 else screen.Y * 0.22
		card.Position = UDim2.fromOffset((screen.X - width) / 2, top)
		arrow.Visible = false
		return
	end
	local spot = cardSpot(rect, screen, margin, width, height)
	card.Position = UDim2.fromOffset(spot.X, spot.Y)
	-- the arrow: on the line from the cut-out's middle to the card's, just outside the cut-out, pointing at it
	local from = (rect.Min + rect.Max) / 2
	local towards = spot + Vector2.new(width, height) / 2 - from
	if towards.Magnitude < 1 then
		arrow.Visible = false
		return
	end
	local half = (rect.Max - rect.Min) / 2
	local reach = math.min(if towards.X ~= 0 then half.X / math.abs(towards.X) else math.huge, if towards.Y ~= 0 then half.Y / math.abs(towards.Y) else math.huge)
	local edge = from + towards * reach
	local unit = towards.Unit
	local size = ARROW.Size * measured.scale
	local bob = (0.5 + 0.5 * math.sin(os.clock() * 2 * math.pi / ARROW.BobSeconds)) * ARROW.Bob * measured.scale
	local at = edge + unit * (size / 2 + ARROW.Gap * measured.scale + bob)
	arrow.Size = UDim2.fromOffset(size, size)
	arrow.Position = UDim2.fromOffset(at.X, at.Y)
	arrow.Rotation = math.deg(math.atan2(-unit.Y, -unit.X))
	arrow.Visible = true
end

RunService.RenderStepped:Connect(function()
	local rect = targetRect()
	holeRect = rect
	-- the other buttons are locked only while a cut-out is actually showing (nothing lit: nothing locked)
	if rect and target and not locked then
		locked = true
		disableOthers()
	elseif not rect and locked then
		locked = false
		restoreAll()
	end
	local f = fade.Value
	if rect then
		hole.Visible = true
		hole.Position = UDim2.fromOffset(rect.Min.X, rect.Min.Y)
		hole.Size = UDim2.fromOffset(rect.Width, rect.Height)
	else
		hole.Visible = false
	end
	dark.Transparency = 1 - LOOK.Darkness * f
	local pulse = 0.5 + 0.5 * math.sin(os.clock() * LOOK.PulseSpeed)
	glowInner.Transparency = 1 - f * (0.95 - 0.45 * pulse)
	glowOuter.Transparency = 1 - f * (0.45 - 0.3 * pulse)
	card.Visible = text ~= "" and f > 0.01
	if bubble.Text ~= text then
		bubble.Text = text
	end
	card.GroupTransparency = 1 - f
	arrow.ImageTransparency = 1 - f
	if card.Visible then
		placeBubble(rect)
	else
		arrow.Visible = false
	end
	-- a gamepad selects the lit button (once per target, and again if the selection wanders off it)
	if target and target:IsA("GuiButton") and rect and UIKit.UsingGamepad() then
		if selectedFor ~= target or GuiService.SelectedObject == nil then
			selectedFor = target
			GuiService.SelectedObject = target
		end
	end
end)

-- API --------------------------------------------------------------------------------------------------------

local wanted: Instance? = nil
local wantedText = ""
local wantedPicture: string? = nil
local switching = false

-- Moves the spotlight to the wanted target: the old cut-out fades out first, then the new one fades in.
local function switchTo()
	if switching then
		return
	end
	switching = true
	if fade.Value > 0.02 and target ~= nil then
		fadeTo(0)
		task.wait(LOOK.FadeSeconds)
	end
	switching = false
	if wanted ~= target then
		target = wanted
		selectedFor = nil
		locked = false -- (the frame update locks the other buttons once the new cut-out is on screen)
		restoreAll()
	end
	text, picture = wantedText, wantedPicture
	fadeTo(if wantedText ~= "" or target then 1 else 0)
	if wanted ~= target then
		task.spawn(switchTo) -- (it changed again while fading)
	end
end

function Spotlight.Show(newTarget: Instance?, newText: string, newPicture: string?)
	wantedText, wantedPicture = newText, newPicture
	if newTarget ~= wanted or (wanted == nil and text == "" and newText ~= "") then
		wanted = newTarget
		task.spawn(switchTo)
	elseif not switching then
		text, picture = newText, newPicture
	end
end

function Spotlight.Hide()
	if wanted ~= nil or wantedText ~= "" then
		wanted, wantedText = nil, ""
		task.spawn(function()
			fadeTo(0)
			task.wait(LOOK.FadeSeconds)
			if wanted == nil then
				target = nil
				locked = false
				restoreAll()
				text, picture = "", nil
			end
		end)
	end
end

function Spotlight.AllowsTap(point: Vector2?): boolean
	if not target or not target:IsA("BasePart") or not point then
		return true
	end
	local rect = holeRect
	if not rect then
		return true -- (the block isn't on screen: nothing is lit)
	end
	local p = point - root.AbsolutePosition
	return p.X >= rect.Min.X and p.X <= rect.Max.X and p.Y >= rect.Min.Y and p.Y <= rect.Max.Y
end

function Spotlight.Target(): Instance?
	return target
end

return Spotlight
