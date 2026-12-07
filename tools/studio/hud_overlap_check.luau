-- HUD overlap check (a solo Play's CLIENT, from MCP's execute_luau or the command bar): fills the pet inventory past
-- its size (the "Too many pets!" pill), starts a Server Frost Rush (a chip), sends you to your plot, then lays the HUD out
-- at 844x390, 667x375 and the real screen and lists any two of the pill, the chips, the friend boost line, the counter,
-- the menu, PLOT, the right column and the Shatter Now offer whose boxes overlap. The bunnies it adds are deleted again.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local me = Players.LocalPlayer
local function dbg(action, args)
	task.wait(0.3)
	return ReplicatedStorage.DebugRequest:InvokeServer("Run", { Action = action, Target = me.UserId, Args = args or {}, Confirmed = true })
end
local function pets()
	local ok, data = pcall(HttpService.JSONDecode, HttpService, me:GetAttribute("Progress") or "")
	return if ok and type(data) == "table" and data.Pets then data.Pets else {}
end

local before = {}
for _, pet in pets() do
	before[pet.Uid] = true
end
dbg("FillPets", { Count = 53, Locked = "Off" })
dbg("SimulateReceipt", { Product = "ServerFrostRush", GiftTo = 0 })
dbg("SetBlockLevel", { Level = 15 })
ReplicatedStorage.GoHome:FireServer()
task.wait(3)

local root = me.PlayerGui.HUD.Root
local function box(object: GuiObject)
	local at, size = object.AbsolutePosition, object.AbsoluteSize
	return { at.X, at.Y, at.X + size.X, at.Y + size.Y }
end
local function overlap(a, b)
	return a[1] < b[3] and b[1] < a[3] and a[2] < b[4] and b[2] < a[4]
end
local report = {}
for _, size in { Vector2.new(844, 390), Vector2.new(667, 375), false } do
	workspace:SetAttribute("StudioScreenSize", size or nil)
	task.wait(1.5)
	local things = {
		Pill = root.PetsWarning, Friend = root.FriendBoost, Counter = root.Counter, Menu = root.Menu,
		Plot = root.PlotHolder, Side = root.SideColumn,
	}
	for _, chip in root.Chips:GetChildren() do
		if chip:IsA("GuiObject") and chip.Visible then
			things[chip.Name] = chip
		end
	end
	local offer = me.PlayerGui:FindFirstChild("ShatterOffer")
	if offer then
		for _, item in offer:GetDescendants() do
			if item:IsA("GuiButton") and item.Visible and item.AbsoluteSize.X > 50 then
				things.Offer = item
				break
			end
		end
	end
	local boxes, hits = {}, {}
	for name, object in things do
		if object.Visible then
			boxes[name] = box(object)
		end
	end
	for a, boxA in boxes do
		for b, boxB in boxes do
			if a < b and overlap(boxA, boxB) then
				table.insert(hits, a .. " x " .. b)
			end
		end
	end
	table.insert(report, `{if size then `{size.X}x{size.Y}` else "real screen"}: {if #hits > 0 then table.concat(hits, ", ") else "no overlaps"}`)
end
workspace:SetAttribute("StudioScreenSize", nil)
local extra = {}
for _, pet in pets() do
	if not before[pet.Uid] then
		table.insert(extra, pet.Uid)
	end
end
if #extra > 0 then
	ReplicatedStorage.PetRequest:InvokeServer("Delete", extra)
end
return table.concat(report, "\n")
