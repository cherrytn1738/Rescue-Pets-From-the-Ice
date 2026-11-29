--[[
VideoTools (client, Studio only): the debug menu's Video section on your screen (the server's VideoService sends
GameEvent "VideoHud" and "VideoCamera").
  - Hide the HUD: every screen of the game and Roblox's own (chat, player list...) is hidden, and stays hidden as new
    ones appear (banners, toasts), until "Show". The debug menu itself stays: F2 still opens it (its DEBUG button is
    hidden too).
  - Camera moves (VideoPaths): the camera follows the move smoothly and holds its last frame, so a recording never
    snaps back mid-shot; "Stop" gives the camera back (or another move takes over).
Nothing here is saved: leaving Play resets it all.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local Workspace = game:GetService("Workspace")

if not RunService:IsStudio() then
	return
end

local MapConfig = require(ReplicatedStorage.MapConfig)
local VideoPaths = require(ReplicatedStorage.VideoPaths)
local ClientState = require(script.Parent:WaitForChild("ClientState"))

local player = Players.LocalPlayer
local KEEP_SHOWN = { DebugMenu = true } -- (the menu's window: F2 still opens it)

-- ---------------------------------------------------------------- the HUD

local hidden = false
local was = {} -- [ScreenGui] = Enabled before hiding
local debugButtonWas = nil

local function hideOne(gui)
	if gui:IsA("ScreenGui") and not KEEP_SHOWN[gui.Name] and was[gui] == nil then
		was[gui] = gui.Enabled
		gui.Enabled = false
	end
end

local function setHud(show: boolean)
	if show == not hidden then
		return
	end
	hidden = not show
	local debugButton = player.PlayerGui:FindFirstChild("DebugMenu") and player.PlayerGui.DebugMenu:FindFirstChild("DebugButton", true)
	if hidden then
		for _, gui in player.PlayerGui:GetChildren() do
			hideOne(gui)
		end
		if debugButton and debugButton:IsA("GuiObject") then
			debugButtonWas = debugButton.Visible
			debugButton.Visible = false
		end
		pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.All, false)
	else
		for gui, enabled in was do
			if gui.Parent then
				gui.Enabled = enabled
			end
		end
		table.clear(was)
		if debugButton and debugButton:IsA("GuiObject") and debugButtonWas ~= nil then
			debugButton.Visible = debugButtonWas
		end
		pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.All, true)
	end
end

player.PlayerGui.ChildAdded:Connect(function(gui)
	if hidden then
		hideOne(gui)
	end
end)
-- (a window or banner script may switch its screen back on: keep them off while hidden)
task.spawn(function()
	while true do
		task.wait(0.25)
		if hidden then
			for gui in was do
				if gui.Parent and gui.Enabled then
					gui.Enabled = false
				end
			end
			for _, gui in player.PlayerGui:GetChildren() do
				hideOne(gui)
			end
		end
	end
end)

ClientState.Event("VideoHud", function(payload)
	setHud(type(payload) == "table" and payload.Show == true)
end)

-- ---------------------------------------------------------------- camera moves

local playing = nil -- the move being played: { stop = function }

local function places()
	local plotIndex = player:GetAttribute("PlotIndex") or 1
	local folder = Workspace:FindFirstChild("ClientIce")
	local view = folder and folder:FindFirstChild("IceView" .. tostring(plotIndex))
	local block = view and view:FindFirstChild("IceBlock")
	local base = MapConfig.BlockBase(plotIndex)
	local centre = if block then block.Position else base.Position + Vector3.new(0, 7, 0)
	-- the plot's open front faces the plaza (the middle of the map)
	local front = Vector3.new(-centre.X, 0, -centre.Z)
	local look = Workspace.CurrentCamera.CFrame.Position - centre
	return {
		Block = centre,
		Front = if front.Magnitude > 1 then front.Unit else Vector3.zAxis,
		Plaza = Vector3.new(0, MapConfig.Ground, 0),
		Ground = MapConfig.Ground,
		StartYaw = math.atan2(look.X, look.Z),
	}
end

local function play(move: string, seconds: number?)
	if playing then
		playing.stop()
	end
	if move == "Stop" then
		return
	end
	local spec = VideoPaths.Get(move)
	if not spec then
		return
	end
	local camera = Workspace.CurrentCamera
	local at = places()
	local length = seconds or spec.Seconds
	local started = os.clock()
	local name = "VideoCamera" .. tostring(math.random(1, 1e6))
	local me = {}
	function me.stop()
		RunService:UnbindFromRenderStep(name)
		camera.CameraType = Enum.CameraType.Custom
		if playing == me then
			playing = nil
		end
	end
	playing = me
	RunService:BindToRenderStep(name, Enum.RenderPriority.Camera.Value + 1, function()
		local t = (os.clock() - started) / length
		local position, lookAt = VideoPaths.At(move, math.min(t, 1), at)
		camera.CameraType = Enum.CameraType.Scriptable
		camera.CFrame = CFrame.lookAt(position, lookAt) -- (at the end it holds the last frame, until Stop)
	end)
end

ClientState.Event("VideoCamera", function(payload)
	if type(payload) == "table" and type(payload.Move) == "string" then
		play(payload.Move, if type(payload.Seconds) == "number" then payload.Seconds else nil)
	end
end)
