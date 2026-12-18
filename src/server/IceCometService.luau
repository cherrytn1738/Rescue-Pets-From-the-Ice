--[[
IceCometService: the Ice Comet (docs/GAME_DESIGN.md, "Social and events"; GameConfig.IceComet). Server only.

Every 5-8 minutes an Ice Comet lands in the plaza (PlazaService.CometSpot) and stays StaySeconds, then cracks apart.
Any player who walks within Radius studs of it and taps it once (CometTap, no arguments) gets Comet Power: x2 breaking
(damage: Economy.AddDamageExtra) for PowerSeconds, at most once per player per comet. Nothing to break, nobody to beat.
The server decides everything: whether a comet stands, who is in range (the character's position, with RangeSlack
studs of slack for a moving player), the once-per-comet rule, the boost and its timer.

State, for every client to draw (IceComet.client): Workspace.IceComet's attributes State ("Idle" | "Landed"), Id (one
per comet), Spot (Vector3, on the ground), LandsAt and EndsAt (server clock). A player's Comet Power: their attributes
CometPowerEndsAt (server clock), CometPowerMultiplier and CometTapped (the Id of the comet they tapped).
GO! on the landing announcement asks for a teleport beside the comet, within its tap radius (GoHome "Comet":
PlazaService, the PLOT button's rules); ArrivalCFrame picks the spot. Once the tap gives Comet Power, the player goes
back to their block (PlazaService.ReturnFromComet: the spot they left if it was within tap range, else their plot's
tap spot), ReturnSeconds later; whoever is still beside the comet when it goes, then.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local GameConfig = require(ReplicatedStorage.GameConfig)
local Analytics = require(script.Parent.Analytics)
local Economy = require(script.Parent.Economy)
local IceCometRules = require(script.Parent.IceCometRules)
local PlazaService = require(script.Parent.PlazaService)

local IceCometService = {}

local SETTINGS = GameConfig.IceComet
local state -- the Folder with the attributes
local powers = {} -- [player] = os.clock() time their Comet Power ends
local tapped = {} -- [player] = the comet Id they tapped
local lastTap = {} -- [player] = os.clock() of their last CometTap request
local cometId = 0
local endsAt = 0 -- os.clock() time the standing comet goes
local random = Random.new()
local spawnNow = false
local listeners = {}

-- callback(player) when a player gets Comet Power.
function IceCometService.OnPower(callback)
	table.insert(listeners, callback)
end

function IceCometService.PowerMultiplier(player: Player): number
	local untilTime = powers[player]
	if untilTime and os.clock() < untilTime then
		return SETTINGS.PowerMultiplier
	end
	return 1
end

function IceCometService.IsLanded(): boolean
	return state ~= nil and state:GetAttribute("State") == "Landed"
end

-- Where GO! puts a player: on the ground ArriveDistance studs from the comet (inside its tap Radius), on the plaza's side of it (a little to
-- one side or the other, so a crowd doesn't land in one spot), facing the comet. Nil when no comet stands.
function IceCometService.ArrivalCFrame(): CFrame?
	if not IceCometService.IsLanded() then
		return nil
	end
	return IceCometRules.Arrival(PlazaService.CometSpot, random:NextNumber(-0.6, 0.6), SETTINGS)
end

local function givePower(player: Player)
	powers[player] = os.clock() + SETTINGS.PowerSeconds
	player:SetAttribute("CometPowerMultiplier", SETTINGS.PowerMultiplier)
	player:SetAttribute("CometPowerEndsAt", Workspace:GetServerTimeNow() + SETTINGS.PowerSeconds)
	player:SetAttribute("CometTapped", cometId)
	for _, callback in listeners do
		task.spawn(callback, player)
	end
end

-- Comet Power without a comet (an advent door): `seconds` more of it, added to any still running. It lasts while the
-- player stays in this server (like a comet's).
function IceCometService.GivePower(player: Player, seconds: number)
	local now = os.clock()
	local left = math.max(0, (powers[player] or 0) - now)
	powers[player] = now + left + seconds
	player:SetAttribute("CometPowerMultiplier", SETTINGS.PowerMultiplier)
	player:SetAttribute("CometPowerEndsAt", Workspace:GetServerTimeNow() + left + seconds)
	for _, callback in listeners do
		task.spawn(callback, player)
	end
end

local function onTap(player: Player)
	local now = os.clock()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local ok = IceCometRules.CanTap({
		now = now,
		lastTapAt = lastTap[player],
		landed = IceCometService.IsLanded(),
		endsAt = endsAt,
		cometId = cometId,
		tappedId = tapped[player],
		alive = root ~= nil and humanoid ~= nil and humanoid.Health > 0,
		offset = if root then (root :: BasePart).Position - PlazaService.CometSpot else nil,
	}, SETTINGS)
	if not (lastTap[player] and now - lastTap[player] < IceCometRules.TapCooldown) then
		lastTap[player] = now -- (a request inside the cooldown doesn't restart it)
	end
	if not ok then
		return
	end
	tapped[player] = cometId
	givePower(player)
	-- a GO! trip: back to their block, within tap range, once they've seen the power come on
	task.delay(SETTINGS.ReturnSeconds, PlazaService.ReturnFromComet, player)
	Analytics.Custom(player, "CometTapped", SETTINGS.PowerMultiplier)
	print(`[Comet] {player.Name} tapped comet {cometId}: x{SETTINGS.PowerMultiplier} breaking for {SETTINGS.PowerSeconds} s`)
end

-- One comet, from landing to fading. Returns when it has gone.
local function runComet()
	cometId += 1
	local now = Workspace:GetServerTimeNow()
	endsAt = os.clock() + SETTINGS.StaySeconds
	state:SetAttribute("Id", cometId)
	state:SetAttribute("Spot", PlazaService.CometSpot)
	state:SetAttribute("LandsAt", now)
	state:SetAttribute("EndsAt", now + SETTINGS.StaySeconds)
	state:SetAttribute("State", "Landed")
	local present = #Players:GetPlayers()
	for _, player in Players:GetPlayers() do
		Analytics.Custom(player, "CometSpawned", present)
	end
	print(`[Comet] comet {cometId} landed ({present} player(s) here)`)
	while os.clock() < endsAt do
		task.wait(0.25)
	end
	state:SetAttribute("State", "Idle")
	PlazaService.EndCometTrips()
	local taps = 0
	for _, id in tapped do
		if id == cometId then
			taps += 1
		end
	end
	print(`[Comet] comet {cometId} faded; {taps} player(s) tapped it`)
end

-- Debug: the next comet lands now.
function IceCometService.SpawnNow(): boolean
	if IceCometService.IsLanded() then
		return false
	end
	spawnNow = true
	return true
end

-- Debug: the standing comet goes now (its fade plays on every client).
function IceCometService.EndNow(): boolean
	if not IceCometService.IsLanded() then
		return false
	end
	endsAt = os.clock()
	return true
end

function IceCometService.Start()
	state = Instance.new("Folder")
	state.Name = "IceComet"
	state:SetAttribute("State", "Idle")
	state:SetAttribute("Id", 0)
	state:SetAttribute("Spot", PlazaService.CometSpot)
	state.Parent = Workspace
	-- the comet's look (ServerStorage.PlazaTemplates.IceComet, built by tools/studio/build_templates.luau ONLY = "Plaza")
	-- goes where every client can clone it: the clients draw the comet (IceComet.client)
	local templates = ServerStorage:FindFirstChild("PlazaTemplates")
	for _, name in { "IceComet", "IceCometCrater" } do
		local template = templates and templates:FindFirstChild(name)
		if template and not ReplicatedStorage:FindFirstChild(name) then
			template:Clone().Parent = ReplicatedStorage
		end
	end
	ReplicatedStorage:WaitForChild("CometTap").OnServerEvent:Connect(onTap)
	Economy.AddDamageExtra(IceCometService.PowerMultiplier, true, "IceComet")
	PlazaService.SetCometArrival(IceCometService.ArrivalCFrame)
	Players.PlayerRemoving:Connect(function(player)
		powers[player] = nil
		tapped[player] = nil
		lastTap[player] = nil
	end)
	task.spawn(function()
		while true do
			local waitUntil = os.clock() + random:NextNumber(SETTINGS.MinSeconds, SETTINGS.MaxSeconds)
			while os.clock() < waitUntil and not spawnNow do
				task.wait(0.5)
			end
			spawnNow = false
			if #Players:GetPlayers() > 0 then
				local ok, err = pcall(runComet)
				if not ok then
					warn("[Comet] " .. tostring(err))
					state:SetAttribute("State", "Idle")
				end
			end
		end
	end)
end

return IceCometService
