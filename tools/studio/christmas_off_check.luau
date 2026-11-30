--[[
christmas_off_check.luau (a solo Play's CLIENT, from MCP): turns the Christmas event off and checks that everything it
added is gone, then on again and checks it is back (debug "Christmas event", this test server only). Needs a plot with a
Present Block and the two holiday pets owned (debug: "Make the next block a Present Block", "Give a pet"). Returns one
line per check: ok / FAIL.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local SoundService = game:GetService("SoundService")

local me = Players.LocalPlayer
local lines, failed = {}, 0
local function check(ok, text)
	table.insert(lines, (if ok then "ok    " else "FAIL  ") .. text)
	if not ok then
		failed += 1
	end
end
local function dbg(action, args)
	task.wait(0.3)
	return ReplicatedStorage.DebugRequest:InvokeServer("Run", { Action = action, Target = me.UserId, Args = args or {}, Confirmed = true })
end
local function hats(): number
	local count = 0
	local folder = workspace:FindFirstChild("ClientEffects")
	for _, d in (folder and folder:GetDescendants() or {}) do
		if d.Name == "SantaHat" then
			count += 1
		end
	end
	return count
end
local function playing(): string
	local best, level = "none", 0
	for _, s in SoundService:GetChildren() do
		if s:IsA("Sound") and string.sub(s.Name, 1, 6) == "Music_" and s.IsPlaying and s.Volume > level then
			best, level = s.Name, s.Volume
		end
	end
	return best
end
local function progress()
	local ok, data = pcall(HttpService.JSONDecode, HttpService, me:GetAttribute("Progress") or "")
	return if ok then data else {}
end
local function owns(id: string): boolean
	for _, pet in progress().Pets or {} do
		if pet.CreatureId == id then
			return true
		end
	end
	return false
end
local grid = me.PlayerGui.HUD.Root.Menu.Grid
local plot = workspace.Plots:FindFirstChild("Plot" .. (me:GetAttribute("PlotIndex") or 0))

-- on ------------------------------------------------------------------------------------------------
dbg("ChristmasSwitch", { State = "On" })
task.wait(4)
check(workspace:GetAttribute("ChristmasOn") == true, "on: ChristmasOn is true")
check(workspace:FindFirstChild("Christmas") ~= nil, "on: Workspace.Christmas is up")
check(grid:FindFirstChild("AdventButton") and grid.AdventButton.Visible, "on: the ADVENT button shows")
check(hats() > 0, `on: the pets wear Santa hats ({hats()})`)
check(plot and plot.Block:GetAttribute("PresentBlock") == true, "on: the plot's block is a Present Block")
local spawnOn = workspace:FindFirstChildOfClass("SpawnLocation").Position
check((spawnOn - Vector3.new(0, 0.5, 0)).Magnitude > 10, "on: the spawn has moved out from under the tree")
task.wait(3)
check(string.find(playing(), "Christmas", 1, true) ~= nil, `on: the music is the Christmas track ({playing()})`)

-- off -----------------------------------------------------------------------------------------------
dbg("ChristmasSwitch", { State = "Off" })
task.wait(5)
check(workspace:GetAttribute("ChristmasOn") == false, "off: ChristmasOn is false")
check(workspace:FindFirstChild("Christmas") == nil, "off: nothing left in the world (Workspace.Christmas gone)")
check((workspace:FindFirstChildOfClass("SpawnLocation").Position - Vector3.new(0, 0.5, 0)).Magnitude < 0.01, "off: the spawn is back in the middle")
check(not (grid:FindFirstChild("AdventButton") and grid.AdventButton.Visible), "off: no ADVENT button")
check(hats() == 0, `off: the hats are gone ({hats()})`)
check(plot and plot.Block:GetAttribute("PresentBlock") == false, "off: the Present Block was unwrapped")
check(owns("GingerbreadPenguin") and owns("JingleReindeer"), "off: the holiday pets are kept")
local tool = me.Character and me.Character:FindFirstChild("IceTool")
check(tool and tool:GetAttribute("Skin") == "CandyCane", "off: the candy-cane skin is kept")
local reply = ReplicatedStorage.RedeemCode:InvokeServer("MERRYXMAS")
check(not reply.ok, `off: MERRYXMAS is refused ("{reply.message}")`)
task.wait(3)
check(string.find(playing(), "Christmas", 1, true) == nil, `off: the Christmas music has stopped ({playing()})`)
local settings = me.PlayerGui:FindFirstChild("SettingsWindow")
check(settings and not settings:FindFirstChild("SantaHats", true).Visible, "off: no Santa hats switch in Settings")

-- on again ------------------------------------------------------------------------------------------
dbg("ChristmasSwitch", { State = "On" })
task.wait(4)
check(workspace:FindFirstChild("Christmas") ~= nil and hats() > 0 and grid.AdventButton.Visible, "on again: decorations, hats and the ADVENT button are back")
table.insert(lines, if failed == 0 then "ALL OK" else `{failed} FAILED`)
return table.concat(lines, "\n")
