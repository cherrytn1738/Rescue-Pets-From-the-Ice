-- The tutorial's spotlight and words (docs/GAME_DESIGN.md, "UI and controls"), following the saved step
-- (TutorialService on the server moves it on):
--   1 Tap the ice!  2 Build an Ice Pick Post (15 crystals)  3 Free your first creature  4 Equip your new pet
--   5 Buy a better tool (the Stone Hammer in UPGRADES; until it's affordable, the ice is lit with the crystals still
--     needed)  6 done: the tutorial code is shown once (GameConfig.Tutorial).
-- Each step lights what to click (Spotlight: the rest of the screen goes dark and can't be clicked):
--   the ice block in your plot (steps 1 and 3; off your plot the PLOT button is lit instead, with the words
--   to press it: a new player spawns in the plaza, facing the Christmas tree, with the plot behind them; the
--   guide line, PlotGuide, shows the way home too), the BUILD button and then the Ice Pick Post's buy button in the Build
--   window (step 2), the PETS button and then Equip Best in the Pets window (step 4). Its words sit on a card with the
--   step's picture, and an arrow points from them at what to press (Spotlight).
-- Another window open (a popup, the shop) hides the spotlight until it closes, and so does a big banner (the rescue
-- banner, the Book's card) until it has played. When a window's step is done (the Ice
-- Pick Post bought, the pet equipped), that window closes by itself a moment later, so the next step shows at once.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local GameConfig = require(ReplicatedStorage.GameConfig)
local MapConfig = require(ReplicatedStorage.MapConfig)
local NumberFormat = require(ReplicatedStorage.NumberFormat)
local UpgradeConfig = require(ReplicatedStorage.UpgradeConfig)
local UIKit = require(ReplicatedStorage.UIKit)
local ClientState = require(script.Parent:WaitForChild("ClientState"))
local IceBlocks = require(script.Parent:WaitForChild("IceBlocks"))
local Spotlight = require(script.Parent:WaitForChild("Spotlight"))
local Banners = require(script.Parent:WaitForChild("Banners"))

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- Each step: the words while its window is closed, the HUD button that opens it, and inside that window
-- the control to press (found by name) with its own words; the picture on the words' card (UITheme.Icons), and
-- off your plot the Plot tile's (AWAY_PICTURE). The buttons are named as their tiles show them.
local STEPS = {
	{ Text = "Tap the ice to crack it!", Picture = "Breaking", Target = "Ice", Away = "Your ice is on your plot: press Plot!" },
	{ Text = "Build an Ice Pick Post: press Build", Picture = "Building_IcePickPost", Target = "Build", Window = "BuildWindow",
		Find = { "IcePickPost", "BuyButton" }, InWindow = "Buy the Ice Pick Post!" },
	{ Text = "Keep tapping: free your first creature!", Picture = "IceBlock", Target = "Ice", Away = "Back to your ice: press Plot!" },
	{ Text = "Equip your new pet: press Pets", Picture = "Pets", Target = "Pets", Window = "PetsWindow",
		Find = { "EquipBest" }, InWindow = "Press Equip Best to equip your pet!" },
}
-- step 5: a better tool (the tools are the biggest early boost); while its price isn't in hand the ice is lit instead
local TOOL = UpgradeConfig.Get(GameConfig.Tutorial.Tool)
local TOOL_NAME = UpgradeConfig.Tools[TOOL.Tier].Name
STEPS[GameConfig.Tutorial.ToolStep] = { Text = "Better tools hit harder: press Upgrades", Picture = GameConfig.Tutorial.Tool, Target = "Upgrades",
	Window = "UpgradesWindow", Find = { GameConfig.Tutorial.Tool, "BuyButton" }, InWindow = `Buy the {TOOL_NAME}!`, Cost = TOOL.Cost,
	Earn = `Keep tapping: {NumberFormat.Short(TOOL.Cost)} crystals buys a {TOOL_NAME}!`, Away = "Back to your ice: press Plot!" }
local AWAY_PICTURE = "Home"

local buttons = {}

local codeShown = false
ClientState.Event("TutorialDone", function(payload)
	if codeShown then
		return
	end
	codeShown = true
	-- (after the Pets window closes: it closes by itself a moment after EQUIP BEST)
	Banners.Big("Tutorial done!", `Free code: {payload.Code} (CODES button)`, Color3.fromRGB(130, 255, 200), 6, nil, { WaitForWindows = true })
end)

local function inOwnPlot(index: number): boolean
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root then
		return false
	end
	local localPos = MapConfig.PlotCFrame(index):PointToObjectSpace(root.Position)
	local half = MapConfig.PlotSize / 2 + MapConfig.TapMargin
	return math.abs(localPos.X) <= half and math.abs(localPos.Z) <= half
end

-- The control inside an open window: the path of names under it (the first match of each).
local function findIn(window: ScreenGui, path: { string }): GuiObject?
	local node: Instance? = window
	for _, name in path do
		node = node and node:FindFirstChild(name, true)
	end
	return if node and node:IsA("GuiObject") then node else nil
end

local function menuButton(name: string): GuiButton?
	if buttons[name] == nil then
		buttons[name] = false
		task.spawn(function()
			buttons[name] = UIKit.MenuButton(name)
		end)
	end
	return buttons[name] or nil
end

local lastStep = nil
RunService.RenderStepped:Connect(function()
	local data = ClientState.Data()
	local step = data and data.TutorialStep or GameConfig.Tutorial.Done
	if lastStep and step > lastStep and STEPS[lastStep] and STEPS[lastStep].Window then
		local done = playerGui:FindFirstChild(STEPS[lastStep].Window)
		task.delay(0.7, function()
			if done and done:IsA("ScreenGui") and done.Enabled then
				UIKit.CloseAll()
			end
		end)
	end
	lastStep = step
	local info = STEPS[step]
	if info and info.Cost and (data.Crystals or 0) < info.Cost and not (info.Window and playerGui:FindFirstChild(info.Window)
		and playerGui[info.Window].Enabled) then
		-- (the step's price isn't in hand yet: keep tapping, the ice lit)
		info = { Text = info.Earn, Picture = info.Picture, Target = "Ice", Away = info.Away }
	end
	if not info or not Banners.Free() then
		-- (a big banner or the Book's card first: the rescue moment plays out, then the next step shows; on a phone
		-- the step's words would sit under the banner)
		Spotlight.Hide()
		return
	end
	if info.Target == "Ice" then
		if UIKit.AnyWindowOpen() then
			Spotlight.Hide()
			return
		end
		local index = player:GetAttribute("PlotIndex")
		local view = type(index) == "number" and IceBlocks.View(index) or nil
		local home = type(index) == "number" and inOwnPlot(index)
		if view and view.present and home then
			Spotlight.Show(view.block, info.Text, info.Picture)
		elseif view and not home then
			Spotlight.Show(menuButton("Plot"), info.Away, AWAY_PICTURE)
		else
			Spotlight.Show(nil, info.Text, info.Picture) -- (no plot yet, or between two blocks: the words only)
		end
		return
	end
	local window = playerGui:FindFirstChild(info.Window)
	local windowOpen = window ~= nil and window:IsA("ScreenGui") and window.Enabled
	if windowOpen then
		local control = findIn(window, info.Find)
		Spotlight.Show(control, if control then info.InWindow else info.Text, info.Picture)
	elseif UIKit.AnyWindowOpen() then
		Spotlight.Hide() -- (another window: the spotlight waits until it closes)
	else
		local button = menuButton(info.Target)
		Spotlight.Show(button, info.Text, info.Picture)
	end
end)
