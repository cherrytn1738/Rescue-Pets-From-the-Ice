-- The Ice Comet on your screen (docs/GAME_DESIGN.md, "Social and events"). CometView draws the comet in the world;
-- this tells you about it: a message when one lands ("tap it once for x2 breaking"), and a banner when your tap
-- gives you Comet Power (the server sets your CometTapped / CometPowerEndsAt attributes).
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Banners = require(script.Parent:WaitForChild("Banners"))
local CometView = require(script.Parent:WaitForChild("CometView"))

local player = Players.LocalPlayer
local state = Workspace:WaitForChild("IceComet")

CometView.Start()

local announced = state:GetAttribute("Id") or 0
local function onComet()
	local id = state:GetAttribute("Id") or 0
	if state:GetAttribute("State") == "Landed" and id ~= announced then
		announced = id
		local landsAt = state:GetAttribute("LandsAt") or 0
		if Workspace:GetServerTimeNow() - landsAt < 5 then
			Banners.Toast("An Ice Comet landed in the plaza! Tap it once for x2 breaking!", Color3.fromRGB(140, 230, 255))
		end
	end
end
state:GetAttributeChangedSignal("State"):Connect(onComet)
state:GetAttributeChangedSignal("Id"):Connect(onComet)

player:GetAttributeChangedSignal("CometTapped"):Connect(function()
	Banners.Big("COMET POWER x2!", "Breaking is doubled for 60 seconds", Color3.fromRGB(140, 230, 255), 1.6)
end)
