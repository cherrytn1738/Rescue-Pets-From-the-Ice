-- Puts the camera behind the character whenever the server moves it to its plot (on spawn, and with
-- the Home button), so the player looks at their ice, not back at the plaza.
--
-- The gamepad's camera matches the mouse's: the same default distance (Roblox's 12.5 studs) and the same zoom limits
-- (the Player's CameraMin/MaxZoomDistance, untouched). One change: Roblox's camera cycles 20 -> 10 -> first person on a
-- right-stick click (R3), easy to press by accident while turning the camera, which suddenly looks zoomed right in. Here
-- R3 steps between ZOOM_STEPS instead (the default first), never into first person.
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local ZOOM_STEPS = { 12.5, 20, 30 } -- studs from the character, R3 steps through them in turn

-- Moves Roblox's camera to `distance` by holding its zoom limits there for a frame (its camera clamps to them), then
-- gives the player's own limits back.
local zooming = false
local function zoomTo(distance: number)
	if zooming then
		return
	end
	zooming = true
	local low, high = player.CameraMinZoomDistance, player.CameraMaxZoomDistance
	distance = math.clamp(distance, low, high)
	player.CameraMaxZoomDistance = math.max(distance, low)
	player.CameraMinZoomDistance = distance
	player.CameraMaxZoomDistance = distance
	task.wait(0.05)
	player.CameraMaxZoomDistance = high
	player.CameraMinZoomDistance = low
	zooming = false
end

ContextActionService:BindActionAtPriority("IceGamepadZoom", function(_, state)
	if state ~= Enum.UserInputState.Begin then
		return Enum.ContextActionResult.Sink
	end
	local camera = Workspace.CurrentCamera
	local now = (camera.CFrame.Position - camera.Focus.Position).Magnitude
	local nextStep = ZOOM_STEPS[1]
	for _, step in ZOOM_STEPS do
		if step > now + 1 then
			nextStep = step
			break
		end
	end
	task.spawn(zoomTo, nextStep)
	return Enum.ContextActionResult.Sink
end, false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.ButtonR3)

local function behind(root: BasePart)
	local camera = Workspace.CurrentCamera
	local look = root.CFrame.LookVector
	camera.CFrame = CFrame.lookAt(root.Position - look * 16 + Vector3.new(0, 7, 0), root.Position + look * 6)
end

local function watch(character: Model)
	local root = character:WaitForChild("HumanoidRootPart", 10) :: BasePart?
	if not root then
		return
	end
	-- a jump of more than 30 studs in one step is the server moving us (spawn, Home)
	local last = root.Position
	task.spawn(function()
		while character.Parent do
			local now = root.Position
			if (now - last).Magnitude > 30 then
				behind(root)
			end
			last = now
			task.wait()
		end
	end)
end

player.CharacterAdded:Connect(watch)
if player.Character then
	task.spawn(watch, player.Character)
end
