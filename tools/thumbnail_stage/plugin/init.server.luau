--[[
Thumbnail Stage plugin (local plugin, built into Studio's Plugins folder by tools/thumbnail_stage/build_stage.py).

A "Thumbnail Stage" toolbar (Panel, Frame Guide, Reset Scene) and a panel of buttons for the fiddly parts of
arranging a thumbnail in the stage place (ThumbnailStage.rbxl): poses, faces, variants, ice, the tool in hand,
lighting looks, the 16:9 frame guide and putting everything back on the shelf. Every button that changes the scene is
one undo step (Ctrl+Z).

The buttons do their work through the stage's own StageKit module (ServerStorage.ThumbnailStage.StageKit). In any
other place (the game) the plugin does nothing at all: no StageKit, no changes.
]]
local ChangeHistoryService = game:GetService("ChangeHistoryService")
local RunService = game:GetService("RunService")
local Selection = game:GetService("Selection")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

if RunService:IsRunning() then
	return -- (a Play session: the buttons are for Edit mode)
end

local FrameGuide = require(script.FrameGuide)

-- StageKit, loaded again when its source changes (build_stage.py kit): require keeps a module's first result, so a
-- fresh copy is required.
local kitSource = nil
local kit = nil
local function stageKit()
	local home = ServerStorage:FindFirstChild("ThumbnailStage")
	local module = home and home:FindFirstChild("StageKit")
	if not module then
		return nil
	end
	if module.Source ~= kitSource then
		local ok, loaded = pcall(require, module:Clone()) -- (left out of the place: no undo step)
		if not ok then
			warn("[Thumbnail Stage] StageKit didn't load: " .. tostring(loaded))
			return kit
		end
		kitSource, kit = module.Source, loaded
	end
	return kit
end

---------------------------------------------------------------------------------------------------------------------
-- the panel
---------------------------------------------------------------------------------------------------------------------

local widget = plugin:CreateDockWidgetPluginGui("ThumbnailStagePanel",
	DockWidgetPluginGuiInfo.new(Enum.InitialDockState.Right, false, false, 300, 720, 240, 320))
widget.Title = "Thumbnail Stage"
widget.Name = "ThumbnailStagePanel"

local theme = settings().Studio.Theme
local function colour(style)
	return theme:GetColor(style)
end

local scroll = Instance.new("ScrollingFrame")
scroll.Size = UDim2.fromScale(1, 1)
scroll.BackgroundColor3 = colour(Enum.StudioStyleGuideColor.MainBackground)
scroll.BorderSizePixel = 0
scroll.ScrollBarThickness = 6
scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
scroll.CanvasSize = UDim2.new()
scroll.Parent = widget
local list = Instance.new("UIListLayout")
list.Padding = UDim.new(0, 4)
list.SortOrder = Enum.SortOrder.LayoutOrder
list.Parent = scroll
local pad = Instance.new("UIPadding")
pad.PaddingLeft, pad.PaddingRight, pad.PaddingTop, pad.PaddingBottom = UDim.new(0, 8), UDim.new(0, 8), UDim.new(0, 8), UDim.new(0, 8)
pad.Parent = scroll

local order = 0
local function nextOrder()
	order += 1
	return order
end

local status = Instance.new("TextLabel")
status.LayoutOrder = 10000
status.Size = UDim2.new(1, 0, 0, 0)
status.AutomaticSize = Enum.AutomaticSize.Y
status.BackgroundTransparency = 1
status.TextWrapped = true
status.TextXAlignment = Enum.TextXAlignment.Left
status.Font = Enum.Font.SourceSans
status.TextSize = 15
status.TextColor3 = colour(Enum.StudioStyleGuideColor.DimmedText)
status.Text = ""

local function say(text: string)
	status.Text = text
end

local function header(text: string, hint: string)
	local label = Instance.new("TextLabel")
	label.LayoutOrder = nextOrder()
	label.Size = UDim2.new(1, 0, 0, 0)
	label.AutomaticSize = Enum.AutomaticSize.Y
	label.BackgroundTransparency = 1
	label.RichText = true
	label.TextWrapped = true
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Font = Enum.Font.SourceSans
	label.TextSize = 15
	label.TextColor3 = colour(Enum.StudioStyleGuideColor.MainText)
	label.Text = `<b><font size="17">{text}</font></b>  <font color="#9aa4b2">{hint}</font>`
	label.Parent = scroll
end

local function grid(buttons)
	local holder = Instance.new("Frame")
	holder.LayoutOrder = nextOrder()
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.new(1, 0, 0, 0)
	holder.AutomaticSize = Enum.AutomaticSize.Y
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.new(0.5, -3, 0, 28)
	layout.CellPadding = UDim2.fromOffset(6, 4)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = holder
	for index, spec in buttons do
		local button = Instance.new("TextButton")
		button.Name = spec[1]
		button.LayoutOrder = index
		button.Text = spec[1]
		button.Font = Enum.Font.SourceSansSemibold
		button.TextSize = 15
		button.TextColor3 = colour(Enum.StudioStyleGuideColor.ButtonText)
		button.BackgroundColor3 = colour(Enum.StudioStyleGuideColor.Button)
		button.BorderSizePixel = 0
		button.AutoButtonColor = true
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 4)
		corner.Parent = button
		button.Activated:Connect(spec[2])
		button.Parent = holder
	end
	holder.Parent = scroll
end

---------------------------------------------------------------------------------------------------------------------
-- actions (each one undo step)
---------------------------------------------------------------------------------------------------------------------

local function run(name: string, action)
	local k = stageKit()
	if not k then
		say("This isn't the stage: open Documents\\RobloxProjects\\ThumbnailStage\\ThumbnailStage.rbxl.")
		return
	end
	local recording = ChangeHistoryService:TryBeginRecording("Thumbnail Stage: " .. name)
	local ok, result = pcall(function()
		k.EnsureTemplates() -- (put back what a Rojo connection would have removed)
		return action(k)
	end)
	if recording then
		ChangeHistoryService:FinishRecording(recording,
			if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
	end
	if ok then
		say(result or (name .. ": done."))
	else
		say(name .. ": " .. tostring(result))
		warn("[Thumbnail Stage] " .. name .. ": " .. tostring(result))
	end
end

local function needs(k, kind: string, what: string)
	local found = k.Selected(Selection:Get(), kind)
	if #found == 0 then
		error("select " .. what .. " first (click it in the viewport).", 0)
	end
	return found
end

local function poseButton(label: string, pose: string)
	return { label, function()
		run("Pose " .. label, function(k)
			local made = {}
			for _, avatar in needs(k, "Avatar", "an avatar") do
				table.insert(made, k.Pose(avatar, pose, Workspace.CurrentCamera.CFrame))
			end
			Selection:Set(made)
			return `Pose: {label}.`
		end)
	end }
end

local function faceButton(label: string, face: string)
	return { label, function()
		run("Face " .. label, function(k)
			for _, avatar in needs(k, "Avatar", "an avatar") do
				k.Face(avatar, face)
			end
			return `Face: {label}.`
		end)
	end }
end

local VARIANT_NAMES = { AbsoluteZero = "Absolute Zero" }
local function variantButton(variant: string)
	local label = VARIANT_NAMES[variant] or variant
	return { label, function()
		run("Variant " .. label, function(k)
			local made = {}
			for _, pet in needs(k, "Pet", "a pet") do
				table.insert(made, k.SetVariant(pet, variant))
			end
			Selection:Set(made)
			return `Variant: {label}.`
		end)
	end }
end

local function iceButton(label: string, kind: string?)
	return { label, function()
		run("Ice: " .. label, function(k)
			for _, pet in needs(k, "Pet", "a pet") do
				k.Freeze(pet, kind)
			end
			return `Ice: {label}.`
		end)
	end }
end

local function lookButton(label: string, look: string)
	return { label, function()
		run("Lighting " .. label, function(k)
			k.SetLighting(look, Selection:Get())
			return `Lighting: {label}.` .. (if look == "Studio" then " (the lights aim at what's selected; press again after moving it)" else "")
		end)
	end }
end

local function guideToggle()
	local shown = FrameGuide.Toggle(plugin)
	say(if shown then "Frame guide on: turn it off before the screenshot." else "Frame guide off.")
end

local function resetScene()
	run("Reset scene", function(k)
		return k.Reset()
	end)
end

header("POSE", "select an avatar")
grid({
	poseButton("Standing", "Standing"), poseButton("Pick on shoulder", "PickOnShoulder"),
	poseButton("Pick at side", "HoldAtSide"), poseButton("Swinging", "Swinging"),
	poseButton("Cheering", "Cheering"), poseButton("Pointing", "Pointing"),
	poseButton("Shocked", "Shocked"), poseButton("Look back", "LookBack"),
})
header("FACE", "select an avatar")
grid({ faceButton("Smile", "Smile"), faceButton("Smug", "Smug") })
header("VARIANT", "select a pet")
grid({
	variantButton("Normal"), variantButton("Frosted"), variantButton("Crystal"), variantButton("Aurora"),
	variantButton("Prismatic"), variantButton("Celestial"), variantButton("Eternal"), variantButton("AbsoluteZero"),
})
header("ICE", "select a pet")
grid({ iceButton("Clear ice", "Clear"), iceButton("Real ice", "Real"), iceButton("Mid-shatter", "Shatter"), iceButton("Remove ice", nil) })
header("HAND PICKAXE", "select an avatar + a tool (Ctrl-click)")
grid({
	{ "Give tool", function()
		run("Hand pickaxe", function(k)
			local tools = needs(k, "Tool", "an avatar and a tool from the TOOLS row (Ctrl-click both)")
			local id = tools[1]:GetAttribute("Tool")
			for _, avatar in needs(k, "Avatar", "an avatar and a tool (Ctrl-click both)") do
				k.Hand(avatar, id)
			end
			Selection:Set(k.Selected(Selection:Get(), "Avatar"))
			return `In hand: {tools[1].Name}.`
		end)
	end },
	{ "Empty hands", function()
		run("Empty hands", function(k)
			for _, avatar in needs(k, "Avatar", "an avatar") do
				k.Hand(avatar, nil)
			end
			return "Empty hands."
		end)
	end },
})
header("LIGHTING", "the whole scene")
grid({
	lookButton("Bright day", "BrightDay"), lookButton("Golden sunset", "GoldenSunset"),
	lookButton("Aurora night", "AuroraNight"), lookButton("Studio", "Studio"),
})
header("SCENE", "")
grid({ { "Frame guide", guideToggle }, { "Reset scene", resetScene } })
status.Parent = scroll

---------------------------------------------------------------------------------------------------------------------
-- the toolbar
---------------------------------------------------------------------------------------------------------------------

local toolbar = plugin:CreateToolbar("Thumbnail Stage")
local panelButton = toolbar:CreateButton("ThumbnailStagePanel", "Show the Thumbnail Stage panel (poses, faces, variants, ice, tools, lighting)", "", "Panel")
local guideButton = toolbar:CreateButton("ThumbnailStageGuide", "Show or hide the 16:9 frame guide (turn it off for the screenshot)", "", "Frame Guide")
local resetButton = toolbar:CreateButton("ThumbnailStageReset", "Put everything back on the props shelf (Ctrl+Z undoes it)", "", "Reset Scene")
for _, b in { panelButton, guideButton, resetButton } do
	b.ClickableWhenViewportHidden = true
end
panelButton.Click:Connect(function()
	widget.Enabled = not widget.Enabled
	panelButton:SetActive(widget.Enabled)
end)
widget:GetPropertyChangedSignal("Enabled"):Connect(function()
	panelButton:SetActive(widget.Enabled)
end)
guideButton.Click:Connect(function()
	guideToggle()
	guideButton:SetActive(FrameGuide.Shown())
end)
resetButton.Click:Connect(resetScene)

-- only the stage: elsewhere the buttons stay greyed out
task.defer(function()
	local isStage = stageKit() ~= nil
	for _, b in { panelButton, guideButton, resetButton } do
		b.Enabled = isStage
	end
	if isStage then
		say("Select an avatar or pet, then press a button. Ctrl+Z undoes any button.")
		if stageKit().GameScriptsHere() > 0 then
			-- (the stage has no scripts of its own: these came from connecting Rojo here)
			say("The game's scripts are in the stage: Rojo was connected here. Disconnect Rojo in this window "
				.. "(never connect it in the stage), then rebuild the stage (README).")
			warn("[Thumbnail Stage] the game's scripts were synced into the stage by Rojo: disconnect it here and rebuild the stage")
		end
		-- (the smug face is painted at run time: EditableImages aren't saved with the place)
		pcall(function()
			stageKit().RefreshFaces()
		end)
	else
		say("This isn't the stage: open Documents\\RobloxProjects\\ThumbnailStage\\ThumbnailStage.rbxl.")
	end
end)

plugin.Unloading:Connect(function()
	FrameGuide.Hide()
end)
