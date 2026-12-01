--[[
PetFade (client): keeps pets out of your way on screen (docs/GAME_DESIGN.md, "Living with giant pets"). Used for the
pets following everyone (PetFollow), the creature in your rescue moment (RescueMoment) and the creature frozen in an
ice block (IceBlocks). Every frame, for each pet:
  - any of it within NEAR_CAMERA studs of the camera (or the camera inside it): it disappears completely;
  - any of it on the line from the camera to your avatar (head or middle) or to your ice block (middle or top), or
    behind an open window: it fades to SEE_THROUGH (mostly see-through).
It tests the pet's real parts (each Part or MeshPart's box, wings and tails included), after a quick test against a
sphere round the whole pet. Display only (LocalTransparencyModifier): nothing changes for anyone else.

  PetFade.Frame(camera)                       once per frame, before Want: where the camera and your avatar are
  PetFade.Want(parts, centre, radius, rules?)  0, SEE_THROUGH or 1 for a pet made of these parts inside this sphere;
                                              rules "Near" = only the camera rule, "Frozen" = the camera rule and
                                              see-through while any window is open (the creature frozen in the ice),
                                              "NotIce" = not the ice block's line (the rescue moment: it stands there)
  PetFade.Set(parts, amount, shown) -> shown  shows it (only when it changed)
  PetFade.Sphere(model) -> centre, radius     a sphere round a model (its bounding box)
]]
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local UIKit = require(game:GetService("ReplicatedStorage").UIKit)

local PetFade = {}

PetFade.SEE_THROUGH = 0.75 -- a pet in the way
PetFade.NEAR_CAMERA = 4 -- studs: any of a pet this close to the camera hides it completely

local player = Players.LocalPlayer
local eye = Vector3.zero
local targets = {} -- the points to keep in view: your avatar, then your ice block
local avatarTargets = 0 -- (how many of them are your avatar's)
local windowRects, windowsAt = {}, -10
local block, blockAt = nil, -10
local cameraRef = nil

-- Your own ice block (each client draws them: Workspace.ClientIce.IceView<plot>.IceBlock), looked up now and then.
local function myBlock(now: number): BasePart?
	if now - blockAt < 1 and (not block or block.Parent) then
		return block
	end
	blockAt = now
	block = nil
	local folder = Workspace:FindFirstChild("ClientIce")
	local view = folder and folder:FindFirstChild("IceView" .. tostring(player:GetAttribute("PlotIndex")))
	local found = view and view:FindFirstChild("IceBlock")
	if found and found:IsA("BasePart") then
		block = found
	end
	return block
end

-- The open windows' panels on screen (a pet behind one fades), looked up a few times a second.
local function refreshWindows(now: number)
	if now - windowsAt < 0.25 then
		return
	end
	windowsAt = now
	table.clear(windowRects)
	if not UIKit.AnyWindowOpen() then
		return
	end
	for _, gui in player.PlayerGui:GetChildren() do
		if gui:IsA("ScreenGui") and gui.Enabled and string.sub(gui.Name, -6) == "Window" then
			local root = gui:FindFirstChild("Root")
			local panel = root and root:FindFirstChild("Panel")
			if panel and panel:IsA("GuiObject") and panel.Visible then
				table.insert(windowRects, { panel.AbsolutePosition, panel.AbsolutePosition + panel.AbsoluteSize })
			end
		end
	end
end

function PetFade.Frame(camera: Camera)
	local now = os.clock()
	cameraRef = camera
	eye = camera.CFrame.Position
	table.clear(targets)
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if head and head:IsA("BasePart") then
		table.insert(targets, head.Position)
	end
	if root and root:IsA("BasePart") then
		table.insert(targets, root.Position)
	end
	avatarTargets = #targets
	local ice = myBlock(now)
	if ice then
		table.insert(targets, ice.Position)
		table.insert(targets, ice.Position + Vector3.new(0, ice.Size.Y * 0.4, 0))
	end
	refreshWindows(now)
end

-- One axis of a segment-against-box test (slab method): the segment's [t0, t1] still inside, or nil.
local function slab(p: number, d: number, h: number, t0: number, t1: number): (number?, number?)
	if math.abs(d) < 1e-6 then
		if p < -h or p > h then
			return nil, nil
		end
		return t0, t1
	end
	local u0, u1 = (-h - p) / d, (h - p) / d
	if u0 > u1 then
		u0, u1 = u1, u0
	end
	t0, t1 = math.max(t0, u0), math.min(t1, u1)
	if t0 > t1 then
		return nil, nil
	end
	return t0, t1
end

local function segmentHitsPart(a: Vector3, b: Vector3, part: BasePart): boolean
	local cf, half = part.CFrame, part.Size * 0.5
	local la = cf:PointToObjectSpace(a)
	local d = cf:PointToObjectSpace(b) - la
	local t0, t1 = slab(la.X, d.X, half.X, 0, 1)
	if not t0 then
		return false
	end
	t0, t1 = slab(la.Y, d.Y, half.Y, t0, t1 :: number)
	if not t0 then
		return false
	end
	t0, t1 = slab(la.Z, d.Z, half.Z, t0, t1 :: number)
	return t0 ~= nil
end

local function distanceToPart(point: Vector3, part: BasePart): number
	local half = part.Size * 0.5
	local p = part.CFrame:PointToObjectSpace(point)
	local q = Vector3.new(math.clamp(p.X, -half.X, half.X), math.clamp(p.Y, -half.Y, half.Y), math.clamp(p.Z, -half.Z, half.Z))
	return (p - q).Magnitude
end

-- How close a segment comes to a point (for the quick sphere test).
local function segmentDistance(a: Vector3, b: Vector3, point: Vector3): number
	local ab = b - a
	local t = math.clamp((point - a):Dot(ab) / math.max(ab:Dot(ab), 1e-6), 0, 1)
	return (a + ab * t - point).Magnitude
end

local function visible(part: BasePart): boolean
	return part.Transparency < 1 and part.Parent ~= nil
end

function PetFade.Want(parts: { BasePart }, centre: Vector3, radius: number, rules: string?): number
	-- any of it near the camera (or the camera inside it): gone
	if (centre - eye).Magnitude < radius + PetFade.NEAR_CAMERA then
		for _, part in parts do
			if visible(part) and distanceToPart(eye, part) < PetFade.NEAR_CAMERA then
				return 1
			end
		end
	end
	if rules == "Near" then
		return 0
	elseif rules == "Frozen" then
		-- while a window blurs the world, the creature seen through its ice block's shell stays sharp (Roblox draws it
		-- unblurred, a black shape over the blurred world): see-through, it blurs with the rest
		return if UIKit.AnyWindowOpen() then PetFade.SEE_THROUGH else 0
	end
	-- on the line from the camera to your avatar or your ice block: see-through
	for i, target in targets do
		if rules == "NotIce" and i > avatarTargets then
			break
		end
		local stop = eye + (target - eye) * 0.97 -- (not the point itself: a pet right beside you isn't in the way)
		if segmentDistance(eye, stop, centre) < radius then
			for _, part in parts do
				if visible(part) and segmentHitsPart(eye, stop, part) then
					return PetFade.SEE_THROUGH
				end
			end
		end
	end
	-- behind an open window
	if #windowRects > 0 and cameraRef then
		local camera = cameraRef :: Camera
		local point, onScreen = camera:WorldToViewportPoint(centre)
		if onScreen or point.Z > 0 then
			local screen = Vector2.new(point.X, point.Y) - GuiService:GetGuiInset()
			local reach = radius / math.max(point.Z, 0.1) * camera.ViewportSize.Y / (2 * math.tan(math.rad(camera.FieldOfView) / 2))
			for _, rect in windowRects do
				if screen.X + reach > rect[1].X and screen.X - reach < rect[2].X and screen.Y + reach > rect[1].Y and screen.Y - reach < rect[2].Y then
					return PetFade.SEE_THROUGH
				end
			end
		end
	end
	return 0
end

-- Shows a fade on the parts (LocalTransparencyModifier), only when it moved: setting it on many parts every frame
-- costs. The ends snap, so a pet ends fully shown or fully hidden. Returns what is shown now.
function PetFade.Set(parts: { BasePart }, amount: number, shown: number?): number
	if amount < 0.02 then
		amount = 0
	elseif amount > 0.98 then
		amount = 1
	end
	if shown and (shown == amount or (math.abs(shown - amount) < 0.02 and amount ~= 0 and amount ~= 1)) then
		return shown
	end
	for _, part in parts do
		part.LocalTransparencyModifier = amount
	end
	return amount
end

function PetFade.Sphere(model: Model): (Vector3, number)
	local cf, size = model:GetBoundingBox()
	return cf.Position, size.Magnitude * 0.5
end

-- The parts a model is drawn with (all of them: hidden ones stay hidden whatever the modifier).
function PetFade.Parts(model: Model): { BasePart }
	local list = {}
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			table.insert(list, part)
		end
	end
	return list
end

return PetFade
