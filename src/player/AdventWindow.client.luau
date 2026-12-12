-- The advent calendar (docs/GAME_DESIGN.md, "Christmas event"): 25 wrapped doors, one a day from 1 to 25 December
-- (the server's UTC date). Today's door glows; a missed one can still be opened until the event is switched off; a future one is
-- frosted shut. Tapping a ready door asks the server (AdventRequest "Open", the door's number); the server checks it
-- and gives the reward (AdventService), then the door unwraps here: it shakes, its ribbons fly off, the lid pops and
-- the reward bounces out (crystals, Comet Power, or on the 25th a Golden Gingerbread Penguin) with sparkles.
-- Its ADVENT button joins the HUD's menu only while the event is on (EventRules.Live), with a bouncing "!" while a
-- door is ready; before 1 December the window says "Opens 1 December" and every door is frosted shut. When the
-- event is switched off the button and the window go away. The look (the shared panel shell, the status pill, doors
-- with a hard lip): store-assets/visual-review/ui-redesign/advent/SPEC.md.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local EventConfig = require(ReplicatedStorage.EventConfig)
local EventRules = require(ReplicatedStorage.EventRules)
local IceLooks = require(ReplicatedStorage.IceLooks)
local NumberFormat = require(ReplicatedStorage.NumberFormat)
local ShowcaseKit = require(ReplicatedStorage.ShowcaseKit)
local UITheme = require(ReplicatedStorage.UITheme)
local UIKit = require(ReplicatedStorage.UIKit)
local Audio = require(ReplicatedStorage.Audio)
local ClientState = require(script.Parent:WaitForChild("ClientState"))
local ScreenSparks = require(script.Parent:WaitForChild("ScreenSparks"))

local EVENT = EventConfig.Christmas
local ADVENT = EVENT.Advent
local remote = ReplicatedStorage:WaitForChild("AdventRequest") :: RemoteFunction
local player = Players.LocalPlayer
local Colors = UIKit.Colors
local Icons = UITheme.Icons
local P = UITheme.Panel
local DOOR_CORNER, DOOR_LIP = 18, 6

local GOLD = Color3.fromRGB(255, 214, 80)
local WHITE = Color3.new(1, 1, 1)
local MAX_TILE, MIN_TILE = 150, 96
local PER_ROW = 5

local doors = {} -- [day] = { card, button, wrap, picture, amount, number, ... }
local busy = false
local openDoor -- (below: a door's button calls it)
local givenThisSession = {} -- [day] = what the server said came out (the crystal amount shows instead of the minutes)
local messageUntil = 0 -- the status line keeps a door's message this long before it's redrawn
local status, setStatus, grid, gridLayout

-- What's what -------------------------------------------------------------------------------------

local function opened(): { number }
	local data = ClientState.Data()
	return if data and data.Advent then data.Advent.Opened else {}
end

local function today(): number
	return player:GetAttribute("AdventToday") or 0
end

local function stateOf(day: number): string
	if table.find(opened(), day) then
		return "Opened"
	elseif day > today() then
		return "Locked"
	end
	return if day == today() then "Today" else "Ready"
end

-- The reward's picture and short line, for an opened door (crystal amounts aren't saved: an opened crystal door
-- shows the crystal and its minutes of income).
local function rewardLook(day: number, given): (string?, string, Color3?)
	local reward = ADVENT.Doors[day]
	if reward.Kind == "CrystalBundle" then
		if given and given.Amount then
			return Icons.Crystal, "+" .. NumberFormat.Short(given.Amount)
		end
		return Icons.Crystal, `{math.floor(reward.Seconds / 60)} min`
	elseif reward.Kind == "CometPower" then
		return Icons.IceComet, `x2 {math.floor(reward.Seconds / 60)} min`
	end
	return Icons["Creature_" .. reward.CreatureId], if reward.Golden then "Golden!" else "New pet!", if reward.Golden then GOLD else nil
end

-- The window -----------------------------------------------------------------------------------------

local window = ShowcaseKit.Window("AdventWindow", "Advent Calendar", {
	look = "Panel",
	cornerIcon = UIKit.IconImage("Advent"),
	width = 900,
	height = 680,
	onLayout = function(width, height)
		local statusHeight = status.Size.Y.Offset
		status.Position = UDim2.fromOffset(width / 2, statusHeight / 2)
		grid.Position, grid.Size = UDim2.fromOffset(0, statusHeight + 10), UDim2.fromOffset(width, height - statusHeight - 10)
		local tile = math.clamp(math.floor((width - 24 - (PER_ROW - 1) * UITheme.Sizes.Gap) / PER_ROW), MIN_TILE, MAX_TILE)
		gridLayout.CellSize = UDim2.fromOffset(tile, tile)
	end,
})
local content = window.content
status, setStatus = ShowcaseKit.Pill(content, "Status", 22, "Advent")
status.AnchorPoint = Vector2.new(0.5, 0.5)
grid, gridLayout = UIKit.Scroll(content, "Doors", "Grid")
gridLayout.CellSize = UDim2.fromOffset(MAX_TILE, MAX_TILE)

local function frame(parent: Instance, name: string, color: Color3, props): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundColor3 = color
	f.BorderSizePixel = 0
	for key, value in props or {} do
		(f :: any)[key] = value
	end
	f.Parent = parent
	return f
end

-- The wrapping over a closed door: a gold ribbon each way and a bow where they cross.
local function wrapping(card: Frame): Frame
	local wrap = frame(card, "Wrap", WHITE, { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 5 })
	local stripV = frame(wrap, "RibbonV", GOLD, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.new(0.16, 0, 1, 0), ZIndex = 5 })
	local stripH = frame(wrap, "RibbonH", GOLD, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.new(1, 0, 0.16, 0), ZIndex = 5 })
	for _, strip in { stripV, stripH } do
		UIKit.Stroke(strip, UITheme.Colors.Outline, 2, 0.4)
	end
	for _, side in { -1, 1 } do
		local loop = frame(wrap, "Bow", GOLD, {
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, side * 14, 0.5, -10), Size = UDim2.fromOffset(30, 20),
			Rotation = side * 24, ZIndex = 6,
		})
		UIKit.Corner(loop, 10)
		UIKit.Stroke(loop, UITheme.Colors.Outline, 3)
	end
	local knot = frame(wrap, "Knot", Color3.fromRGB(255, 236, 140), { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, -8), Size = UDim2.fromOffset(16, 16), ZIndex = 7 })
	UIKit.Corner(knot, 8)
	UIKit.Stroke(knot, UITheme.Colors.Outline, 3)
	return wrap
end

local function buildDoor(day: number)
	-- the cell: the hard lip, the door's card above it
	local cell = Instance.new("Frame")
	cell.Name = "Door" .. day
	cell.BackgroundTransparency = 1
	cell.LayoutOrder = day
	cell.Parent = grid
	local lip = frame(cell, "Lip", P.Colours.Lip, { Position = UDim2.fromOffset(0, DOOR_LIP), Size = UDim2.new(1, 0, 1, -DOOR_LIP) })
	UIKit.Corner(lip, DOOR_CORNER)
	local card = ShowcaseKit.Card(cell, "Card", "Crimson")
	card.Size = UDim2.new(1, 0, 1, -DOOR_LIP)
	card.UICorner.CornerRadius = UDim.new(0, DOOR_CORNER)
	card.Frost.UICorner.CornerRadius = UDim.new(0, DOOR_CORNER)
	card.Border.UICorner.CornerRadius = UDim.new(0, DOOR_CORNER - 3)
	card:FindFirstChildOfClass("UIStroke").Color = P.Colours.Outline
	local pop = Instance.new("UIScale")
	pop.Name = "DoorScale"
	pop.Parent = card
	local glow = Instance.new("ImageLabel")
	glow.Name = "Glow"
	glow.BackgroundTransparency = 1
	glow.Image = IceLooks.Textures.Glow or ""
	glow.ImageColor3 = GOLD
	glow.AnchorPoint, glow.Position, glow.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1.5, 1.5)
	glow.ZIndex = 1
	glow.Visible = false
	glow.Parent = card
	local wrap = wrapping(card)
	-- a door not open yet is frosted shut: the frosted lock
	local frost = ShowcaseKit.Picture(card, "FrostLock", "FrostLock")
	frost.Position, frost.Size, frost.ZIndex = UDim2.fromScale(0.5, 0.43), UDim2.fromScale(0.58, 0.58), 5 -- (clear of the day under it)
	local picture = ShowcaseKit.Picture(card, "Reward", nil)
	picture.Position, picture.Size, picture.ZIndex = UDim2.fromScale(0.5, 0.44), UDim2.fromScale(0.74, 0.74), 6
	local amount = UIKit.Label(card, "Amount", "", 24, WHITE)
	amount.AnchorPoint, amount.Position, amount.Size = Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -6), UDim2.new(1, -10, 0, 30)
	amount.TextXAlignment, amount.TextScaled, amount.ZIndex = Enum.TextXAlignment.Center, true, 7
	local badge = frame(card, "Number", WHITE, { Position = UDim2.fromOffset(6, 6), Size = UDim2.fromOffset(40, 40), ZIndex = 8 })
	UIKit.Corner(badge, 20)
	UIKit.Stroke(badge, P.Colours.Outline, 4)
	local number = UIKit.Label(badge, "Text", tostring(day), 26, Color3.fromRGB(190, 24, 40))
	number.Size, number.TextXAlignment, number.ZIndex = UDim2.fromScale(1, 1), Enum.TextXAlignment.Center, 9
	number.Outline.Thickness = 0
	local button = Instance.new("TextButton")
	button.Name = "Open"
	button.Text = ""
	button.BackgroundTransparency = 1
	button.Size = UDim2.fromScale(1, 1)
	button.ZIndex = 10
	button.Parent = card
	UIKit.MarkSelectable(button)
	local door = { card = card, pop = pop, glow = glow, wrap = wrap, frost = frost, picture = picture, amount = amount, button = button, sticker = nil }
	doors[day] = door
	button.Activated:Connect(function()
		openDoor(day)
	end)
end

local function showDoor(day: number, given)
	local door = doors[day]
	given = given or givenThisSession[day]
	local state = stateOf(day)
	local isLast = day == ADVENT.Days
	ShowcaseKit.SetCardPalette(door.card, if state == "Opened" then "Ice" elseif state == "Locked" then "Locked" elseif isLast then "Gold" else "Crimson")
	door.wrap.Visible = state == "Ready" or state == "Today"
	door.wrap.Position, door.wrap.Rotation = UDim2.fromScale(0, 0), 0
	for _, child in door.wrap:GetChildren() do
		if child:IsA("Frame") then
			child.BackgroundTransparency = 0
		end
	end
	door.frost.Visible = state == "Locked"
	door.glow.Visible = state == "Today"
	if door.sticker then
		door.sticker:Destroy()
		door.sticker = nil
	end
	if state == "Today" then
		-- (along the bottom edge, where today's door shows nothing: the corner sticker covered the day's number)
		local tag = ShowcaseKit.Sticker(door.card, "TODAY", "Gold")
		tag.AnchorPoint, tag.Position = Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -6)
		tag.Size, tag.Rotation = UDim2.new(0.8, 0, 0, 28), -3
		door.sticker = tag
	end
	if state == "Opened" then
		local image, line, tint = rewardLook(day, given)
		door.picture.Image = image or ""
		door.picture.Visible = image ~= nil
		door.picture.ImageColor3 = tint or WHITE
		door.amount.Text = line
		door.amount.TextColor3 = tint or WHITE
	else
		door.picture.Visible = false
		door.amount.Text = if state == "Locked" then `{day} Dec` else ""
		door.amount.TextColor3 = Colors.Muted
	end
end

local function render()
	local ready = EventRules.ReadyDoors(EVENT, opened(), today())
	if os.clock() < messageUntil then
		-- (the last door's message stays a moment)
	elseif today() == 0 then
		setStatus("Opens 1 December!", "Blue")
	elseif ready > 0 then
		setStatus(`{ready} door{if ready == 1 then "" else "s"} to open!`, "Blue")
	elseif today() >= ADVENT.Days then
		setStatus("Every door opened. Merry Christmas!", "Blue")
	else
		setStatus("Come back tomorrow for the next door!", "Blue")
	end
	for day = 1, ADVENT.Days do
		showDoor(day)
	end
end

for day = 1, ADVENT.Days do
	buildDoor(day)
end

-- The unwrapping ----------------------------------------------------------------------------------

local function tween(object: Instance, seconds: number, props, style: Enum.EasingStyle?)
	local t = TweenService:Create(object, TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props)
	t:Play()
	return t
end

local function unwrap(day: number, given)
	local door = doors[day]
	-- a shake, the ribbons and the lid fly off, and the reward pops out of the box
	for _, angle in { -9, 8, -6, 4, 0 } do
		tween(door.card, 0.06, { Rotation = angle }).Completed:Wait()
	end
	tween(door.pop, 0.12, { Scale = 1.12 })
	Audio.Play("PresentOpen")
	for _, child in door.wrap:GetChildren() do
		if child:IsA("Frame") then
			local away = if child.Name == "RibbonV" then UDim2.new(child.Position.X.Scale, 0, -0.6, 0)
				elseif child.Name == "RibbonH" then UDim2.new(1.4, 0, child.Position.Y.Scale, 0)
				else UDim2.new(child.Position.X.Scale, child.Position.X.Offset * 4, -0.4, 0)
			tween(child, 0.35, { Position = away, BackgroundTransparency = 1, Rotation = child.Rotation + math.random(-60, 60) })
		end
	end
	task.wait(0.25)
	showDoor(day, given)
	door.wrap.Visible = false
	ShowcaseKit.PopIn(door.picture, 0, 0.2)
	tween(door.pop, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
	UIKit.PlaySound("Reward")
	local absolute = door.card.AbsolutePosition + door.card.AbsoluteSize / 2 - window.content.AbsolutePosition
	ScreenSparks.Burst(window.content, absolute, 18, { Distance = 110, Seconds = 0.8, ZIndex = 30 })
end

openDoor = function(day: number)
	local state = stateOf(day)
	if state == "Opened" then
		return
	end
	if state == "Locked" then
		setStatus(`Door {day} opens on {day} December!`, "Blue")
		UIKit.PlaySound("Locked")
		return
	end
	if busy then
		return
	end
	busy = true
	local ok, reply = pcall(function()
		return remote:InvokeServer("Open", day)
	end)
	if ok and type(reply) == "table" and reply.ok then
		givenThisSession[day] = reply.Reward
		messageUntil = os.clock() + 4
		setStatus(reply.message, "Blue")
		unwrap(day, reply.Reward)
	else
		setStatus(if ok and type(reply) == "table" then reply.message or "" else "The calendar didn't answer. Try again.", "Red")
		UIKit.PlaySound("Invalid")
	end
	busy = false
end

-- The ADVENT button and its "!" ----------------------------------------------------------------------

local grid0 = player:WaitForChild("PlayerGui"):WaitForChild("HUD"):WaitForChild("Root"):WaitForChild("Menu"):WaitForChild("Grid")
local menuButton = ShowcaseKit.HudButton(grid0, "AdventButton", Icons.Advent, "Advent", "Pine")
menuButton.LayoutOrder = 8 -- (the HUD's grid: after Codes, before Daily)
menuButton.Visible = false
local bubble = ShowcaseKit.Alert(menuButton, "ReadyBubble", "Red") -- (the HUD's alert: a door is ready)

menuButton.Activated:Connect(function()
	window.Toggle()
	if window.IsOpen() then
		render()
	end
end)

local function follow()
	local live = EventRules.Live(EVENT.Id)
	menuButton.Visible = live
	if not live and window.IsOpen() then
		window.Close()
	end
	if window.IsOpen() and not busy then
		render()
	end
end
Workspace:GetAttributeChangedSignal(EventRules.LiveAttribute(EVENT.Id)):Connect(follow)
player:GetAttributeChangedSignal("AdventToday"):Connect(follow)
ClientState.Changed(function()
	if window.IsOpen() and not busy then
		render()
	end
end)
follow()

-- the "!" bubble: bouncing while a door is ready, and the open window's today-glow pulsing
task.spawn(function()
	while true do
		local t = os.clock()
		local ready = menuButton.Visible and EventRules.ReadyDoors(EVENT, opened(), today()) > 0 and ClientState.TutorialDone()
		bubble.Visible = ready
		if ready then
			ShowcaseKit.BobAlert(bubble, 2.6)
		end
		if window.IsOpen() then
			for _, door in doors do
				if door.glow.Visible then
					door.glow.ImageTransparency = 0.35 + 0.25 * math.sin(t * 4)
				end
			end
		end
		task.wait(1 / 30)
	end
end)
