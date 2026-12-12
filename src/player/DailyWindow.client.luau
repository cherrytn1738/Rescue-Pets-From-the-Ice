--[[
DailyWindow: the 7-day daily rewards calendar (docs/GAME_DESIGN.md, "Daily rewards"; DailyConfig, DailyRules; the server
is DailyService). The HUD's DAILY button (a bouncing "!" while today's reward is ready) and the plaza's daily chest
(GameEvent "OpenDaily") open it.

The window (the shared panel shell; its look: store-assets/visual-review/ui-redesign/daily/SPEC.md, sizes in
UITheme.DailyWindow): "Daily Rewards" inside the top with our icy calendar over the top-left corner (today's UTC date
written on its page) and the red close button on the top-right corner. Days 1-6 are two rows of three tiles on the left,
day 7 one tall tile on the right spanning both rows. Every tile has a hard lip and a chunky "Day N" tab on its top edge
(today's gold), the reward's name in Title Case and a big picture on a soft sunburst. Claimed days dim with a big green
tick; today's ready tile has a gold outline and glows, pulses and sparkles; future days are bright and still. Day 6 is
icy cyan-white with a frosty shine; day 7 shifts through the aurora's colours with a "Limited!" tag and its name at the
bottom. Under them: Claim! while today's is ready, else "Come back in 5h 12m" counting down to the next UTC day.

Claiming (DailyRequest "Claim"): the tile pops and the tick stamps on (DailyStamp), the rewards fly to the HUD (crystals
to the counter, potions to the luck readout, Comet Power to the chips, Mythic Blocks to PLOT); days 6 and 7 close the
window for a big moment: the new tool turning in a banner (in your hand already) with the DailyFanfare, or the Mythic
Blocks. Gamepad: the D-pad moves over the tiles and the button, A claims (on the button or today's tile), B closes.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Audio = require(ReplicatedStorage.Audio)
local DailyConfig = require(ReplicatedStorage.DailyConfig)
local DailyRules = require(ReplicatedStorage.DailyRules)
local EffectsConfig = require(ReplicatedStorage.EffectsConfig)
local IceLooks = require(ReplicatedStorage.IceLooks)
local ShowcaseKit = require(ReplicatedStorage.ShowcaseKit)
local UIKit = require(ReplicatedStorage.UIKit)
local UITheme = require(ReplicatedStorage.UITheme)
local UpgradeConfig = require(ReplicatedStorage.UpgradeConfig)
local Banners = require(script.Parent:WaitForChild("Banners"))
local ClientState = require(script.Parent:WaitForChild("ClientState"))
local ScreenSparks = require(script.Parent:WaitForChild("ScreenSparks"))
local ToolFX = require(script.Parent:WaitForChild("ToolFX"))

local remote = ReplicatedStorage:WaitForChild("DailyRequest") :: RemoteFunction
local player = Players.LocalPlayer
local Icons = UITheme.Icons
local D = UITheme.DailyWindow
local OUTLINE = D.Outline
local WHITE = Color3.new(1, 1, 1)
local rgb = Color3.fromRGB

local DAYS = #DailyConfig.Days
-- the tiles' looks (our own: icy, never the reference's colours)
local LOOKS = {
	Plain = { top = rgb(170, 238, 255), bottom = rgb(45, 150, 230), rim = rgb(225, 250, 255) },
	-- (a deeper ice blue than it was, so the pale weapon pops; still the frosty special tile with its shine)
	Frost = { top = rgb(205, 240, 255), bottom = rgb(70, 165, 230), rim = WHITE },
}
local AURORA = { rgb(80, 240, 170), rgb(70, 200, 255), rgb(150, 110, 255), rgb(255, 120, 205), rgb(80, 240, 170) }
local RAINBOW = { rgb(255, 70, 80), rgb(255, 150, 40), rgb(255, 220, 60), rgb(90, 230, 110), rgb(60, 220, 255), rgb(70, 120, 255), rgb(170, 90, 255) }
local TAB = UITheme.Chunky.Kinds.Neutral
local TODAY_TAB = UITheme.Chunky.Kinds.Gold
local READY = rgb(255, 230, 120)
local DIM = rgb(10, 20, 40)

local tiles = {} -- [day] = { button, ..., pop: UIScale }
local claimButton, gridFrame
local busy, animating = false, false
local window
local claim -- (below: today's tile and the button call it)
local placePicture -- (below: where a tile's picture goes, claimed or not)

-- Today -------------------------------------------------------------------------------------------

local function now(): number
	return Workspace:GetServerTimeNow()
end

local function today(): number
	local pretend = RunService:IsStudio() and Workspace:GetAttribute("StudioDailyDay")
	if type(pretend) == "number" and pretend > 0 then
		return math.floor(pretend)
	end
	return DailyRules.Today(now())
end

local function calendar()
	local data = ClientState.Data()
	return if data and data.Daily then data.Daily else DailyRules.New(), if data then data.ExclusiveTools or {} else {}
end

local function view()
	local daily, owned = calendar()
	local shown = DailyRules.View(daily, today())
	shown.Owned = owned
	return shown
end

-- Pieces ------------------------------------------------------------------------------------------

local function frame(parent: Instance, name: string, props): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundColor3 = WHITE
	f.BorderSizePixel = 0
	for key, value in props or {} do
		(f :: any)[key] = value
	end
	f.Parent = parent
	return f
end

local function image(parent: Instance, name: string, key: string?, props): ImageLabel
	local picture = Instance.new("ImageLabel")
	picture.Name = name
	picture.BackgroundTransparency = 1
	picture.ScaleType = Enum.ScaleType.Fit
	picture.AnchorPoint = Vector2.new(0.5, 0.5)
	picture.Image = (key and Icons[key]) or ""
	for k, value in props or {} do
		(picture :: any)[k] = value
	end
	picture.Parent = parent
	return picture
end

-- A label that wraps onto lines at the largest size up to maxSize where no word is broken (TextScaled breaks a long word
-- to grow: "TWINBLA / DE") and the text fits its box; never under minSize (18 units = 13.5 px on a phone).
local TextService = game:GetService("TextService")
local function fitWords(label: TextLabel, maxSize: number, minSize: number)
	local width, height = label.Size.X.Offset, label.Size.Y.Offset
	if width <= 0 or height <= 0 then
		return
	end
	local size = maxSize
	while size > minSize do
		local fits = true
		for word in string.gmatch(label.Text, "%S+") do
			if TextService:GetTextSize(word, size, label.Font, Vector2.new(1e6, 1e6)).X > width * 0.96 then
				fits = false
				break
			end
		end
		if fits and TextService:GetTextSize(label.Text, size, label.Font, Vector2.new(width * 0.96, 1e6)).Y <= height then
			break
		end
		size -= 1
	end
	label.TextSize = size
	label.Outline.Thickness = math.clamp(math.floor(size / 9), 2, 4)
end
local function wrapLabel(parent: Instance, name: string, text: string, maxSize: number, minSize: number, color: Color3?): TextLabel
	local label = UIKit.Label(parent, name, text, maxSize, color, true)
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.TextYAlignment = Enum.TextYAlignment.Center
	local function fit()
		fitWords(label, maxSize, minSize)
	end
	label:GetPropertyChangedSignal("Text"):Connect(fit)
	label:GetPropertyChangedSignal("Size"):Connect(fit)
	return label
end

local function sequence(colours: { Color3 }): ColorSequence
	local points = {}
	for index, colour in colours do
		table.insert(points, ColorSequenceKeypoint.new((index - 1) / (#colours - 1), colour))
	end
	return ColorSequence.new(points)
end

local titleCase = UIKit.TitleCase -- ("5 MIN CRYSTALS" -> "5 Min Crystals")

-- The entry a tile shows: its Repeat from the second week on, or once its tool is owned (a day claimed this week keeps
-- showing what it gave: the tool it just gave is owned now)
local function entryFor(day: number, shown)
	return DailyRules.Entry(day, shown.Weeks, if day <= shown.Claimed then nil else shown.Owned)
end

local function buildTile(day: number)
	local entry = DailyConfig.Days[day]
	local style = entry.Style or "Plain"
	local tall = day == DAYS
	local look = LOOKS[style]
	-- the hard lip under the tile (a sibling drawn first: a child always draws over its parent)
	local lip = frame(gridFrame, "Lip" .. day, { ZIndex = 1,
		BackgroundColor3 = (if look then look.bottom else AURORA[3]):Lerp(Color3.new(0, 0, 0), D.Tile.LipShade) })
	UIKit.Corner(lip, D.Tile.Corner)
	local button = Instance.new("TextButton")
	button.Name = "Day" .. day
	button.Text = ""
	button.AutoButtonColor = false
	button.BackgroundColor3 = WHITE
	button.BorderSizePixel = 0
	button.Selectable = true
	button.ZIndex = 1
	button.Parent = gridFrame
	UIKit.Corner(button, D.Tile.Corner)
	local stroke = UIKit.Stroke(button, OUTLINE, D.Tile.Outline)
	local gradient = UIKit.Gradient(button, if look then look.top else AURORA[1], if look then look.bottom else AURORA[3])
	if style == "Aurora" then
		gradient.Color = sequence(AURORA)
		gradient.Rotation = 60
	end
	local frost = UIKit.Checker(button, WHITE, 36, NumberSequence.new(0.82, 0.94))
	frost.Name = "Frost"
	UIKit.Corner(frost, D.Tile.Corner)
	local border = frame(button, "Border", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -8, 1, -8) })
	UIKit.Corner(border, D.Tile.Corner - 4)
	local rim = UIKit.Stroke(border, if look then look.rim else WHITE, 4, 0.15)
	local pop = Instance.new("UIScale")
	pop.Name = "Pop"
	pop.Parent = button
	-- the glow behind today's tile (pulsing) and its sparkles
	-- (a sibling under the tile, drawn first: a child always draws over its parent)
	local glow = image(gridFrame, "Glow" .. day, nil, { Image = IceLooks.Textures.Glow or "", ImageColor3 = READY, ZIndex = 0, Visible = false })
	local sunburst = image(button, "Sunburst", "Sunburst", { ImageTransparency = 0.45, ZIndex = 2 })
	local picture = image(button, "Picture", entry.Picture, { ZIndex = 3 })
	-- a second reward's small picture on the picture's corner (day 7's Mythic Block; the Luck Potion of day 5 and week 2's day 6)
	local badge = image(button, "Badge", if tall then "MythicBlock" else nil, { ZIndex = 4, Rotation = 10, Visible = false })
	local title = wrapLabel(button, "Title", titleCase(entry.Title), 30, 18)
	title.ZIndex = 5
	-- the chunky day tab on the top edge, its lip under it
	local tabLip = frame(button, "TabLip", { AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 6, BackgroundColor3 = TAB[3] })
	UIKit.Corner(tabLip, D.Tab.Corner)
	local tab = frame(button, "Tab", { AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 6 })
	UIKit.Corner(tab, D.Tab.Corner)
	UIKit.Stroke(tab, OUTLINE, D.Tab.Outline)
	local tabGradient = UIKit.Gradient(tab, TAB[1], TAB[2])
	local tabLabel = UIKit.Label(tab, "Text", "Day " .. day, D.Tab.Text)
	tabLabel.TextXAlignment = Enum.TextXAlignment.Center
	tabLabel.Size = UDim2.fromScale(1, 1)
	tabLabel.ZIndex = 7
	tabLabel.Outline.Color = OUTLINE
	local tabDim = frame(tab, "Dim", { BackgroundColor3 = DIM, BackgroundTransparency = 0.42, Size = UDim2.fromScale(1, 1), ZIndex = 8, Visible = false })
	UIKit.Corner(tabDim, D.Tab.Corner)
	local tag, name = nil, nil
	if entry.Tag then
		tag = UIKit.Label(button, "Tag", entry.Tag, 44)
		tag.TextXAlignment = Enum.TextXAlignment.Center
		tag.ZIndex = 6
		tag.Rotation = -4
		local rainbow = Instance.new("UIGradient")
		rainbow.Name = "Rainbow"
		rainbow.Color = sequence(RAINBOW)
		rainbow.Parent = tag
		tag.Outline.Thickness = 4
		tag.AnchorPoint = Vector2.new(0.5, 0.5)
		UIKit.FitOneLine(tag, 52, 5)
		title.Visible = false
	end
	if entry.Name then
		name = wrapLabel(button, "Name", titleCase(entry.Name), 44, 20)
		name.ZIndex = 6
		name.Outline.Thickness = 4
	end
	-- the frosty shine sweeping across day 6 (a band of white in a gradient's transparency, moved along)
	local shine = nil
	if style == "Frost" then
		shine = frame(button, "Shine", { BackgroundTransparency = 0, Size = UDim2.fromScale(1, 1), ZIndex = 4 })
		UIKit.Corner(shine, D.Tile.Corner)
		local band = Instance.new("UIGradient")
		band.Name = "Band"
		band.Rotation = 30
		band.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.42, 1), NumberSequenceKeypoint.new(0.5, 0.45),
			NumberSequenceKeypoint.new(0.58, 1), NumberSequenceKeypoint.new(1, 1) })
		band.Parent = shine
		shine = band
	end
	local dim = frame(button, "Dim", { BackgroundColor3 = DIM, BackgroundTransparency = 0.42, Size = UDim2.fromScale(1, 1), ZIndex = 8, Visible = false })
	UIKit.Corner(dim, D.Tile.Corner)
	local tick = image(button, "Tick", "Tick", { ZIndex = 9, Visible = false, Position = UDim2.fromScale(0.5, 0.55), Size = UDim2.fromScale(0.8, 0.8) })
	local tickScale = Instance.new("UIScale")
	tickScale.Parent = tick
	local sparkles = {}
	for index = 1, 4 do
		table.insert(sparkles, image(button, "Sparkle" .. index, nil, { Image = EffectsConfig.Texture("Sparkle") or "", ZIndex = 10, Visible = false,
			ImageColor3 = rgb(255, 250, 220) }))
	end
	tiles[day] = {
		button = button, lip = lip, stroke = stroke, gradient = gradient, rim = rim, pop = pop, glow = glow, sunburst = sunburst, picture = picture,
		badge = badge, title = title, tab = tab, tabLip = tabLip, tabGradient = tabGradient, tabDim = tabDim, tag = tag, name = name, shine = shine, dim = dim, tick = tick, tickScale = tickScale,
		sparkles = sparkles, tall = tall, style = style,
	}
	button.Activated:Connect(function()
		local shown = view()
		if shown.Ready == day then
			claim()
		else
			UIKit.PlaySound("Locked")
		end
	end)
end

-- Where a tile's picture goes (tile.spot, from the layout): an unclaimed tile's picture with its words, or a claimed
-- tile's: no words, the dimmed picture alone in the middle under the tab and the big tick over it.
function placePicture(tile, claimed: boolean)
	tile.claimed = claimed
	local spot = tile.spot
	if not spot then
		return
	end
	local at = if claimed then spot.claimed else spot.normal
	local size = at.size
	tile.picture.Position, tile.picture.Size = at.position, UDim2.fromOffset(size, size)
	tile.sunburst.Position, tile.sunburst.Size = at.position, UDim2.fromOffset(size * at.rays, size * at.rays)
	if tile.tall and not claimed then
		tile.badge.Position, tile.badge.Size = spot.tallBadge, UDim2.fromOffset(size * 0.36, size * 0.36)
	else
		local badge = if tile.tall then 0.36 else 0.5
		tile.badge.Position = UDim2.fromOffset(at.position.X.Offset + size * 0.36, at.position.Y.Offset + size * 0.28)
		tile.badge.Size = UDim2.fromOffset(size * badge, size * badge)
	end
	local tick = math.max(size, 40) * 0.92
	tile.tick.Position, tile.tick.Size = at.position + UDim2.fromOffset(0, size * 0.04), UDim2.fromOffset(tick, tick)
	tile.title.Visible = not claimed and tile.tag == nil
	if tile.name then
		tile.name.Visible = not claimed
	end
	if tile.tag then
		tile.tag.Visible = not claimed
	end
end

-- What every tile shows now: its reward (week 1 or its repeat), claimed, ready or still.
local function render()
	if animating or not gridFrame then
		return
	end
	local shown = view()
	for day, tile in tiles do
		local entry = entryFor(day, shown)
		tile.picture.Image = Icons[entry.Picture] or ""
		tile.title.Text = titleCase(if tile.narrow and entry.Short then entry.Short else entry.Title)
		if tile.name then
			tile.name.Text = titleCase(entry.Name or entry.Title)
		end
		if tile.tall then
			-- day 7's free Mythic Block beside the scythe (week 1 only: from then on the picture is the Mythic Blocks)
			local hasBlock = false
			for _, reward in entry.Rewards do
				hasBlock = hasBlock or (reward.Kind == "MythicBlock" and entry.Picture ~= "MythicBlock" and entry.Picture ~= "MythicBlock3")
			end
			tile.badge.Visible = hasBlock
		else
			tile.badge.Image = (entry.Badge and Icons[entry.Badge]) or ""
			tile.badge.Visible = entry.Badge ~= nil
		end
		local claimed = day <= shown.Claimed
		tile.dim.Visible = claimed
		tile.tabDim.Visible = claimed
		tile.tick.Visible = claimed
		placePicture(tile, claimed)
		tile.tickScale.Scale = 1
		tile.ready = shown.Ready == day
		tile.glow.Visible = tile.ready
		for _, sparkle in tile.sparkles do
			sparkle.Visible = tile.ready
		end
		tile.stroke.Color = if tile.ready then D.Today else OUTLINE
		tile.stroke.Thickness = D.Tile.Outline
		local tabLook = if tile.ready then TODAY_TAB else TAB
		tile.tabGradient.Color = ColorSequence.new(tabLook[1], tabLook[2])
		tile.tabLip.BackgroundColor3 = tabLook[3]
		tile.pop.Scale = 1
	end
	local ready = shown.Ready ~= nil
	if ready then
		UIKit.SetButton(claimButton, "Claim!", "Buy", true)
	else
		local left = DailyRules.SecondsLeft(now())
		UIKit.SetButton(claimButton, `Come back in {left // 3600}h {(left % 3600) // 60}m`, "Done", false)
	end
end

-- Claiming ------------------------------------------------------------------------------------------

local flyRoot
local function hudTarget(kind: string): GuiObject?
	local hud = player.PlayerGui:FindFirstChild("HUD")
	local root = hud and hud:FindFirstChild("Root")
	if not root then
		return nil
	end
	local function find(path: { string }): GuiObject?
		local node: Instance? = root
		for _, step in path do
			node = node and node:FindFirstChild(step)
		end
		return if node and node:IsA("GuiObject") and node.AbsoluteSize.X > 0 then node else nil
	end
	if kind == "Crystals" then
		return find({ "Counter", "Icon" }) or find({ "Counter" })
	elseif kind == "LuckPotion" then
		return find({ "LuckHolder" }) or find({ "Chips" })
	elseif kind == "CometPower" then
		return find({ "Chips" })
	elseif kind == "MythicBlock" then
		return find({ "PlotHolder" })
	end
	return nil
end

local PICTURE_OF = { Crystals = "CrystalPile", LuckPotion = "LuckPotionCut", CometPower = "IceComet", MythicBlock = "MythicBlock" }

-- A copy of the reward's picture flies from the tile to its place on the HUD, then pops there.
local function fly(from: GuiObject, kind: string, delay: number)
	local target = hudTarget(kind)
	if not target or not flyRoot then
		return
	end
	local origin = flyRoot.AbsolutePosition
	local start = from.AbsolutePosition + from.AbsoluteSize / 2 - origin
	local finish = target.AbsolutePosition + target.AbsoluteSize / 2 - origin
	for index = 1, (if kind == "Crystals" then 5 else 1) do
		task.delay(delay + (index - 1) * 0.06, function()
			local size = if kind == "Crystals" then 64 else 110
			local picture = image(flyRoot, "Fly" .. kind, PICTURE_OF[kind], { Position = UDim2.fromOffset(start.X, start.Y),
				Size = UDim2.fromOffset(size, size), ZIndex = 50 })
			local jitter = Vector2.new(math.random(-40, 40), math.random(-30, 30))
			local middle = (start + finish) / 2 + Vector2.new(0, -120) + jitter
			local tween1 = TweenService:Create(picture, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{ Position = UDim2.fromOffset(middle.X, middle.Y), Size = UDim2.fromOffset(size * 1.15, size * 1.15) })
			tween1:Play()
			tween1.Completed:Wait()
			local tween2 = TweenService:Create(picture, TweenInfo.new(0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
				{ Position = UDim2.fromOffset(finish.X, finish.Y), Size = UDim2.fromOffset(size * 0.45, size * 0.45), ImageTransparency = 0.2 })
			tween2:Play()
			tween2.Completed:Wait()
			picture:Destroy()
			if index == 1 then
				ScreenSparks.Burst(flyRoot, finish, 8, { Distance = 50, Seconds = 0.5, ZIndex = 51 })
				local scale = target:FindFirstChildOfClass("UIScale")
				if scale then
					TweenService:Create(scale, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, true), { Scale = scale.Scale * 1.12 }):Play()
				end
			end
		end)
	end
end

-- Days 6 and 7: the big moment, once the window has closed.
local function bigMoment(result)
	local tool, blocks = nil, 0
	for _, reward in result.Rewards do
		if reward.Kind == "ExclusiveTool" then
			tool = reward
		elseif reward.Kind == "MythicBlock" then
			blocks += reward.Count
		end
	end
	Audio.Play("DailyFanfare")
	if tool then
		local info = UpgradeConfig.ExclusiveById[tool.Id]
		local colour = IceLooks.ToolSparks[info and info.Tier or 19] or WHITE
		-- the tool is already in hand (the server put it there): wait for it to arrive
		local held
		for _ = 1, 30 do
			local character = player.Character
			held = character and character:FindFirstChild(ToolFX.ToolName)
			if held and held:GetAttribute("Exclusive") == tool.Id then
				break
			end
			held = nil
			task.wait(0.1)
		end
		local subtitle = (info and info.Name or tool.Id) .. (if blocks > 0 then " + a Mythic Block!" else "!")
		Banners.Big("EXCLUSIVE TOOL!", subtitle, colour, 3.8, function(bannerFrame)
			return if held then ToolFX.SpinningTool(bannerFrame, held) else nil
		end)
		if held then
			ToolFX.Flash(held, colour)
		end
	elseif blocks > 0 then
		Banners.Big(if blocks > 1 then `MYTHIC BLOCK x{blocks}!` else "FREE MYTHIC BLOCK!", "Your next blocks are Mythic!", rgb(200, 140, 255), 3.4, nil,
			{ Image = Icons[if blocks > 1 then "MythicBlock3" else "MythicBlock"] })
	end
end

claim = function()
	if busy or animating then
		return
	end
	busy = true
	local ok, result = pcall(remote.InvokeServer, remote, "Claim")
	busy = false
	if not ok or type(result) ~= "table" or not result.ok then
		UIKit.PlaySound("Invalid")
		Banners.Toast(if ok and type(result) == "table" and result.message then result.message else "The calendar didn't answer. Try again.", "Red")
		return
	end
	local tile = tiles[result.Day]
	if not tile then
		return
	end
	animating = true
	-- the tile pops, the tick stamps on
	tile.glow.Visible = false
	for _, sparkle in tile.sparkles do
		sparkle.Visible = false
	end
	TweenService:Create(tile.pop, TweenInfo.new(0.14, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, true), { Scale = 1.12 }):Play()
	for _, dim in { tile.dim, tile.tabDim } do
		dim.Visible = true
		dim.BackgroundTransparency = 1
		TweenService:Create(dim, TweenInfo.new(0.25), { BackgroundTransparency = 0.42 }):Play()
	end
	placePicture(tile, true) -- (the words go, the picture moves to the middle under the tick)
	tile.tick.Visible = true
	tile.tickScale.Scale = 2.4
	tile.tick.ImageTransparency = 1
	task.delay(0.12, function()
		Audio.Play("DailyStamp")
		TweenService:Create(tile.tickScale, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		TweenService:Create(tile.tick, TweenInfo.new(0.12), { ImageTransparency = 0 }):Play()
		local at = tile.button.AbsolutePosition + tile.button.AbsoluteSize / 2 - window.content.AbsolutePosition
		ScreenSparks.Burst(window.content, at, 14, { Distance = 90, Seconds = 0.7, ZIndex = 30 })
	end)
	-- the rewards fly to the HUD
	local big = false
	for index, reward in result.Rewards do
		if reward.Kind == "ExclusiveTool" or (reward.Kind == "MythicBlock" and result.Day >= 6) then
			big = true
		end
		if reward.Kind ~= "ExclusiveTool" then
			fly(tile.picture, reward.Kind, 0.45 + (index - 1) * 0.25)
		end
	end
	task.delay(if big then 1.1 else 1.4, function()
		animating = false
		render()
		if big then
			window.Close()
			task.delay(0.25, bigMoment, result)
		end
	end)
end

-- The window -------------------------------------------------------------------------------------------

local dateLabel
window = ShowcaseKit.Window("DailyWindow", "Daily Rewards", {
	look = "Panel",
	cornerIcon = UIKit.IconImage("Calendar"),
	width = 1000,
	height = 660,
	firstSelection = function()
		local shown = view()
		if shown.Ready and claimButton then
			return claimButton
		end
		return tiles[math.min(DAYS, shown.Claimed + 1)] and tiles[math.min(DAYS, shown.Claimed + 1)].button or nil
	end,
	onOpen = function()
		render()
	end,
	onLayout = function(width, height)
		local gap = 14
		local buttonHeight = math.clamp(math.floor(height * 0.14), 54, 78)
		local gridHeight = height - buttonHeight - gap
		local tabRise = math.clamp(math.floor(gridHeight * 0.05), 12, 20)
		local cell = (width - 3 * gap) / 4.25
		local tallWidth = width - 3 * (cell + gap)
		local rowHeight = (gridHeight - 2 * tabRise - gap) / 2
		gridFrame.Size = UDim2.fromOffset(width, gridHeight)
		for day, tile in tiles do
			local w, h, x, y
			local normal -- (where the picture sits on an unclaimed tile)
			if tile.tall then
				w, h, x, y = tallWidth, gridHeight - tabRise, 3 * (cell + gap), tabRise
			else
				local column, row = (day - 1) % 3, (day - 1) // 3
				w, h, x, y = cell, rowHeight, column * (cell + gap), tabRise + row * (rowHeight + gap + tabRise)
			end
			tile.button.Position, tile.button.Size = UDim2.fromOffset(x, y), UDim2.fromOffset(w, h - D.Tile.Lip)
			tile.lip.Position, tile.lip.Size = UDim2.fromOffset(x, y + D.Tile.Lip), UDim2.fromOffset(w, h - D.Tile.Lip)
			h -= D.Tile.Lip
			tile.glow.Position, tile.glow.Size = UDim2.fromOffset(x + w / 2, y + h / 2), UDim2.fromOffset(w * 1.45, h * 1.35)
			local tabHeight = math.clamp(math.floor(h * (if tile.tall then 0.1 else 0.22)), 30, 46)
			tile.tab.Size = UDim2.fromOffset(math.min(w * 0.7, 170), tabHeight)
			tile.tab.Position = UDim2.fromOffset(w / 2, 2)
			tile.tabLip.Size, tile.tabLip.Position = tile.tab.Size, UDim2.fromOffset(w / 2, 2 + D.Tab.Lip)
			local top = tabHeight * 0.55 + 2
			if tile.tall then
				local tagHeight = math.clamp(h * 0.1, 34, 60)
				tile.tag.Position, tile.tag.Size = UDim2.fromOffset(w / 2, top + tagHeight / 2 + 2), UDim2.fromOffset(w - 10, tagHeight)
				local nameHeight = math.clamp(h * 0.2, 44, 96)
				tile.name.Position, tile.name.Size = UDim2.fromOffset(8, h - nameHeight - 8), UDim2.fromOffset(w - 16, nameHeight)
				local zoneTop = top + tagHeight + 6
				local zone = h - nameHeight - 12 - zoneTop
				local size = math.min(zone, w * 0.95)
				normal = { position = UDim2.fromOffset(w / 2, zoneTop + zone / 2), size = size, rays = 1.6 }
				tile.title.Position, tile.title.Size = UDim2.fromOffset(0, 0), UDim2.fromOffset(0, 0)
			elseif w > h * 1.25 then
				-- a wide, short tile (a phone's short window): the picture on the left, its name beside it (the short one)
				tile.narrow = true
				local size = math.min(h - top + 4, w * 0.4) -- (the name gets the rest: "Twinblade" whole at 13.5 px)
				normal = { position = UDim2.fromOffset(6 + size / 2, top + (h - top) / 2), size = size, rays = 1.5 }
				tile.title.Position, tile.title.Size = UDim2.fromOffset(size + 8, top), UDim2.fromOffset(w - size - 14, h - top - 4)
			else
				tile.narrow = false
				local titleHeight = math.max(36, math.floor(h * 0.24))
				tile.title.Position, tile.title.Size = UDim2.fromOffset(6, top), UDim2.fromOffset(w - 12, titleHeight)
				local zoneTop = top + titleHeight
				local zone = h - zoneTop - 2
				local size = math.min(zone * 1.08, w * 0.92)
				normal = { position = UDim2.fromOffset(w / 2, zoneTop + zone / 2), size = size, rays = 1.7 }
			end
			-- claimed: no words, the picture alone in the middle under the tab, the big tick over it
			local claimedSize = math.min(h - top - 10, w * (if tile.tall then 0.8 else 0.78))
			tile.spot = {
				normal = normal,
				claimed = { position = UDim2.fromOffset(w / 2, top + (h - top) / 2), size = claimedSize, rays = 1.5 },
				tallBadge = UDim2.fromOffset(w * 0.76, normal.position.Y.Offset + normal.size * 0.36),
			}
			placePicture(tile, tile.claimed == true)
			for index, sparkle in tile.sparkles do
				local spot = ({ Vector2.new(0.14, 0.3), Vector2.new(0.86, 0.38), Vector2.new(0.2, 0.86), Vector2.new(0.82, 0.82) })[index]
				sparkle.Position, sparkle.Size = UDim2.fromOffset(w * spot.X, h * spot.Y), UDim2.fromOffset(28, 28)
			end
		end
		render()
		claimButton.Position = UDim2.fromOffset(width / 2, gridHeight + gap + buttonHeight / 2)
		claimButton.Size = UDim2.fromOffset(math.min(width * 0.62, 560), buttonHeight)
	end,
})
gridFrame = frame(window.content, "Grid", { BackgroundTransparency = 1 })
for day = 1, DAYS do
	buildTile(day)
end
claimButton = UIKit.Button(window.content, "ClaimButton", "Claim!", "Buy", 40)
claimButton.AnchorPoint = Vector2.new(0.5, 0.5)
claimButton.Activated:Connect(function()
	if view().Ready then
		claim()
	else
		UIKit.PlaySound("Locked")
	end
end)
local _, flyRootFrame = UIKit.Screen("DailyFly", 60)
flyRoot = flyRootFrame

-- today's UTC date on the calendar's page
local corner = window.panel:FindFirstChild("CornerIcon")
if corner then
	dateLabel = UIKit.Label(corner, "Date", "", 56, rgb(30, 70, 140))
	dateLabel.AnchorPoint = Vector2.new(0.5, 0.5)
	dateLabel.Position = UDim2.fromScale(0.5, 0.64)
	dateLabel.Size = UDim2.fromScale(0.62, 0.42)
	dateLabel.TextXAlignment = Enum.TextXAlignment.Center
	dateLabel.TextScaled = true -- (the picture is smaller on a phone's short window)
	local most = Instance.new("UITextSizeConstraint")
	most.MaxTextSize = 56
	most.Parent = dateLabel
	dateLabel.Outline.Color = WHITE
	dateLabel.Outline.Thickness = 3
	dateLabel.ZIndex = 8
end

-- The DAILY button and its "!" ---------------------------------------------------------------------------

local menuButton = UIKit.MenuButton("Daily")
local bubble = ShowcaseKit.Alert(menuButton, "ReadyBubble", "Red") -- (the HUD's alert: today's reward waits)

menuButton.Activated:Connect(function()
	window.Toggle()
end)
ClientState.Event("OpenDaily", function()
	if not window.IsOpen() then
		window.Open()
	end
end)
ClientState.Changed(function()
	if window.IsOpen() then
		render()
	end
end)
Workspace:GetAttributeChangedSignal("StudioDailyDay"):Connect(function()
	if window.IsOpen() then
		render()
	end
end)

-- every frame: the bubble, today's tile's glow and sparkles, the aurora and frost, the countdown
local lastCountdown = 0
RunService.RenderStepped:Connect(function()
	local t = os.clock()
	local shown = view()
	bubble.Visible = shown.Ready ~= nil and ClientState.TutorialDone() -- (none during the tutorial: it lights what to press)
	if bubble.Visible then
		ShowcaseKit.BobAlert(bubble, 0.9)
	end
	if not window.IsOpen() then
		return
	end
	if dateLabel then
		dateLabel.Text = tostring(os.date("!*t", today() * DailyConfig.DaySeconds + 43200).day)
	end
	for _, tile in tiles do
		tile.sunburst.Rotation = (t * 10) % 360
		if tile.style == "Aurora" then
			tile.gradient.Offset = Vector2.new(math.sin(t * 0.6) * 0.35, 0)
			tile.gradient.Rotation = 60 + math.sin(t * 0.4) * 25
			if tile.tag then
				tile.tag.Rainbow.Offset = Vector2.new((t * 0.25) % 2 - 1, 0)
			end
		end
		if tile.shine then
			tile.shine.Offset = Vector2.new(((t % 3.2) / 3.2) * 2.4 - 1.2, 0)
		end
		if tile.ready and not animating then
			local pulse = 0.5 + 0.5 * math.sin(t * 3.2)
			tile.pop.Scale = 1 + 0.035 * pulse
			tile.glow.ImageTransparency = 0.25 + 0.3 * (1 - pulse)
			tile.stroke.Thickness = 5 + 2 * pulse
			for index, sparkle in tile.sparkles do
				local phase = (t * 1.6 + index * 0.37) % 1
				sparkle.ImageTransparency = phase
				sparkle.Size = UDim2.fromOffset(16 + 26 * math.sin(phase * math.pi), 16 + 26 * math.sin(phase * math.pi))
				sparkle.Rotation = t * 90 + index * 40
			end
		end
	end
	if t - lastCountdown > 1 and not animating then
		lastCountdown = t
		if not shown.Ready then
			local left = DailyRules.SecondsLeft(now())
			UIKit.SetButton(claimButton, `Come back in {left // 3600}h {(left % 3600) // 60}m`, "Done", false)
		end
	end
end)

print("[Daily] window ready")
