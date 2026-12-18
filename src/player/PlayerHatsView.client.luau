--[[
PlayerHatsView (client): what YOU see of the players' Santa hats (PlayerHats, on the server). With "Santa hats" off
in Settings (the same switch as the pets' hats: SantaHat.Wanted), you see no Santa hat on anyone. Only the Santa hat
itself is shown or hidden, on this client's copy; nothing else on an avatar is ever touched, and nothing is sent.
]]
local Players = game:GetService("Players")

local SantaHat = require(script.Parent:WaitForChild("SantaHat"))

local function show(character: Model, wanted: boolean)
	local santa = character:FindFirstChild("SantaHat")
	if not (santa and santa:IsA("Accessory") and santa:GetAttribute("SantaHat") == true) then
		return
	end
	for _, part in santa:GetDescendants() do
		if part:IsA("BasePart") then
			local want = if wanted then 0 else 1
			if part.Transparency ~= want then
				part.Transparency = want
			end
		end
	end
end

-- a hat arriving (a respawn, the event switched on) follows your setting at once, not on the next round
local function watch(character: Model)
	character.ChildAdded:Connect(function(child)
		if child.Name == "SantaHat" then
			task.defer(function()
				show(character, SantaHat.Wanted())
			end)
		end
	end)
end
local function onPlayer(player: Player)
	player.CharacterAdded:Connect(watch)
	if player.Character then
		watch(player.Character)
	end
end
Players.PlayerAdded:Connect(onPlayer)
for _, player in Players:GetPlayers() do
	onPlayer(player)
end

while true do
	local wanted = SantaHat.Wanted()
	for _, player in Players:GetPlayers() do
		if player.Character then
			show(player.Character, wanted)
		end
	end
	task.wait(0.5)
end
