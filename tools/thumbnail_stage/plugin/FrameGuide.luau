--[[
FrameGuide: the Thumbnail Stage's 16:9 overlay in the viewport (Studio only; drawn in CoreGui, never part of the
place). The 1920x1080 frame fitted to the viewport (outside it dimmed), the top band kept free for the "1 in X"
text, and the area that stays readable when the thumbnail is shown as a small tile. Turn it off for the screenshot.
]]
local CoreGui = game:GetService("CoreGui")

local FrameGuide = {}

-- shares of the frame (x, y, width, height)
FrameGuide.TopBand = 0.25 -- the top quarter: the "1 in X" text goes here, keep it free of subjects
FrameGuide.SmallTile = { 0.14, 0.27, 0.72, 0.66 } -- keep the subject inside: what still reads at a small tile size

local gui: ScreenGui? = nil

local function box(parent: Instance, name: string, colour: Color3, transparency: number): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundColor3 = colour
	f.BackgroundTransparency = transparency
	f.BorderSizePixel = 0
	f.Parent = parent
	return f
end

local function text(parent: Instance, value: string, colour: Color3, position: UDim2, anchor: Vector2)
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 0.35
	label.BackgroundColor3 = Color3.new(0, 0, 0)
	label.BorderSizePixel = 0
	label.AutomaticSize = Enum.AutomaticSize.XY
	label.Size = UDim2.new()
	label.Position, label.AnchorPoint = position, anchor
	label.Font = Enum.Font.SourceSansBold
	label.TextSize = 15
	label.TextColor3 = colour
	label.Text = " " .. value .. " "
	label.Parent = parent
	return label
end

local function outline(frame: Frame, colour: Color3, thickness: number)
	local stroke = Instance.new("UIStroke")
	stroke.Color = colour
	stroke.Thickness = thickness
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = frame
end

local function build()
	local screen = Instance.new("ScreenGui")
	screen.Name = "ThumbnailStageFrameGuide"
	screen.IgnoreGuiInset = true
	screen.DisplayOrder = 1000
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local root = box(screen, "Root", Color3.new(), 1)
	root.Size = UDim2.fromScale(1, 1)
	local dims = {}
	for _, name in { "DimTop", "DimBottom", "DimLeft", "DimRight" } do
		dims[name] = box(root, name, Color3.new(0, 0, 0), 0.45)
	end
	local frame = box(root, "Frame16x9", Color3.new(), 1)
	outline(frame, Color3.fromRGB(255, 214, 80), 2)
	text(frame, "1920 x 1080 (16:9)", Color3.fromRGB(255, 214, 80), UDim2.new(1, -4, 1, -4), Vector2.new(1, 1))
	local band = box(frame, "TopBand", Color3.fromRGB(255, 70, 70), 0.82)
	band.Size = UDim2.fromScale(1, FrameGuide.TopBand)
	outline(band, Color3.fromRGB(255, 110, 110), 1)
	text(band, 'TOP BAND: keep free for the "1 in X" text', Color3.fromRGB(255, 170, 170), UDim2.new(0.5, 0, 1, -4), Vector2.new(0.5, 1))
	local tile = box(frame, "SmallTile", Color3.new(), 1)
	local t = FrameGuide.SmallTile
	tile.Position, tile.Size = UDim2.fromScale(t[1], t[2]), UDim2.fromScale(t[3], t[4])
	outline(tile, Color3.fromRGB(90, 230, 255), 2)
	text(tile, "SMALL TILE: keep the subject inside", Color3.fromRGB(140, 240, 255), UDim2.new(0, 4, 0, 4), Vector2.zero)
	for i = 1, 2 do -- (the thirds, faint)
		local v = box(frame, "ThirdV" .. i, Color3.new(1, 1, 1), 0.82)
		v.Size, v.Position = UDim2.new(0, 1, 1, 0), UDim2.fromScale(i / 3, 0)
		local h = box(frame, "ThirdH" .. i, Color3.new(1, 1, 1), 0.82)
		h.Size, h.Position = UDim2.new(1, 0, 0, 1), UDim2.fromScale(0, i / 3)
	end
	local function layout()
		local size = root.AbsoluteSize
		local w, h = size.X, size.Y
		local fw, fh = w, w * 9 / 16
		if fh > h then
			fh, fw = h, h * 16 / 9
		end
		local x, y = (w - fw) / 2, (h - fh) / 2
		frame.Position, frame.Size = UDim2.fromOffset(x, y), UDim2.fromOffset(fw, fh)
		dims.DimTop.Position, dims.DimTop.Size = UDim2.fromOffset(0, 0), UDim2.fromOffset(w, y)
		dims.DimBottom.Position, dims.DimBottom.Size = UDim2.fromOffset(0, y + fh), UDim2.fromOffset(w, h - y - fh)
		dims.DimLeft.Position, dims.DimLeft.Size = UDim2.fromOffset(0, y), UDim2.fromOffset(x, fh)
		dims.DimRight.Position, dims.DimRight.Size = UDim2.fromOffset(x + fw, y), UDim2.fromOffset(w - x - fw, fh)
	end
	root:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	screen.Parent = CoreGui
	layout()
	return screen
end

function FrameGuide.Shown(): boolean
	return gui ~= nil and gui.Parent ~= nil
end

function FrameGuide.Hide()
	if gui then
		gui:Destroy()
		gui = nil
	end
end

function FrameGuide.Toggle(_plugin): boolean
	if FrameGuide.Shown() then
		FrameGuide.Hide()
		return false
	end
	gui = build()
	return true
end

return FrameGuide
