--[[
SwingLab (client, Studio only): a tuning panel for the swings' feel, in Play (store-assets/visual-review/swings/
SWING_SPEC.md, section 12). F4, or the debug action "Swing Lab". Never in a live server: this script and the server's
actions both check RunService:IsStudio().

 * Pickers: the tool tier (1-20: debug SwingLabTool sets it; 19 and 20 the exclusive tools), the family (its tier
   nearest the current one) and the variant (PickSwing.ForceVariant; or they take turns).
 * Buttons: Tap, Tap 3/s, 6/s, 10/s (TapInput's VideoTap: the real tap path) and Stop; Final blow (debug
   SwingLabFinalBlow holds your block for your next hit, then taps); Slow-mo 0.25x (PickSwing.SetTimeScale); A/B (your
   edits or the last saved tuning); Reset (the tuning the game loaded with); Save.
 * Sliders: every SwingConfig.Tunables number, the held family's and the shared ones, grouped. A change applies at once
   (SwingConfig.Apply); one that moves the poses (Poses) rebuilds every swing animation 0.2 s after the slider stops,
   as temporary animations (SwingAnimations.Register) that PickSwing plays in place of the uploads. The trail's
   numbers are set on the tool in your hand. The Rhythm Streak's (group Streak): those the server uses (Server = true:
   hits per note, break gap, bonus per note, the Crescendo) go to the server too (debug SwingLabStreak).
 * Save sends the numbers that differ from SwingConfig's own to the server (debug SwingLabSave: checked there, kept in
   the Workspace attribute SwingLabTuning, never saved); python tools/swing_lab_save.py writes them into
   SwingTuning.luau.
 * Building attacks (AttackConfig.Tunables, group "Building attacks: tuning", under the swing's): every timing, size
   and curve of the eight buildings' attacks, the turret's fire (sizes, glow, lifetimes, rates, light, and each
   palette's colours as R, G and B), every building's colours by tier (R, G and B), in AttackConfig.LabSubs' order, applied at once
   (AttackConfig.TuningSet: the next attack uses them). Pick now, Lamp now, ... Mirror now start that building's next attack on your plot at once
   (BuildingAttacks.FireNow), Attacks 0.25x slows them (BuildingAttacks.SetTimeScale). Save prints the changed ones in
   Output, ready to paste into AttackConfig.Timings, AttackConfig.Fire and the looks (A/B and Reset cover them too).
 * Reveal: ladder climb (RouletteConfig.Tunables, group "Reveal: ladder climb", in RouletteConfig.LabSubs' order): the
   climb's holds and speed-up, each rung's final hold, the ladder's layout and look, the words, each rung's colour (R, G
   and B), applied at once (RouletteConfig.TuningSet: the next reveal uses them). Climb 1 ... Climb 7 play the climb to
   that rung over a silhouette (debug LadderClimb, no block breaks); Sounds switches the set they play (the chosen one,
   A, B). Save prints the changed ones in Output, ready to paste into RouletteConfig (A/B and Reset cover them too).
While the Lab has been opened, your swings play the animations it built from the current poses (the same as the
uploads until something changes).
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")

if not RunService:IsStudio() then
	return
end

local AttackConfig = require(ReplicatedStorage.AttackConfig)
local RouletteConfig = require(ReplicatedStorage.RouletteConfig)
local SwingAnimations = require(ReplicatedStorage.SwingAnimations)
local SwingConfig = require(ReplicatedStorage.SwingConfig)
local SwingRules = require(ReplicatedStorage.SwingRules)
local UpgradeConfig = require(ReplicatedStorage.UpgradeConfig)
local ActionMenu = require(script.Parent:WaitForChild("ActionMenu"))
local PickSwing = require(script.Parent:WaitForChild("PickSwing"))
local BuildingAttacks = require(script.Parent:WaitForChild("BuildingAttacks"))

local LOOK = ActionMenu.Look
local ACCENT = Color3.fromRGB(255, 170, 60)
local WIDTH = 380
local ROW = 30
local REBUILD_AFTER = 0.2

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("DebugRequest") :: RemoteFunction

-- The tuning ---------------------------------------------------------------------------------------------------------

-- The building attacks' tunables, as Lab entries: their paths "Attack:Swing.WindUp" (AttackConfig's own, Real).
local ATTACK_PREFIX = "Attack:"
local attackEntries = {}
for _, entry in AttackConfig.Tunables do
	local copy = table.clone(entry)
	copy.Real = entry.Path
	copy.Path = ATTACK_PREFIX .. entry.Path
	copy.Attack = true
	copy.Group = AttackConfig.LabGroup
	table.insert(attackEntries, copy)
end
-- The reveal's ladder climb, the same way: "Reveal:Climb.Hold" (RouletteConfig's own, Real).
local REVEAL_PREFIX = "Reveal:"
local revealEntries = {}
for _, entry in RouletteConfig.Tunables do
	local copy = table.clone(entry)
	copy.Real = entry.Path
	copy.Path = REVEAL_PREFIX .. entry.Path
	copy.Reveal = true
	copy.Group = RouletteConfig.LabGroup
	table.insert(revealEntries, copy)
end

local function getValue(entry): number?
	if entry.Attack then
		return AttackConfig.TuningGet(entry.Real)
	elseif entry.Reveal then
		return RouletteConfig.TuningGet(entry.Real)
	end
	return SwingConfig.Get(entry.Path)
end

local function snapshot()
	local values = {}
	for _, entry in SwingConfig.Tunables do
		values[entry.Path] = SwingConfig.Get(entry.Path)
	end
	for _, entry in attackEntries do
		values[entry.Path] = getValue(entry)
	end
	for _, entry in revealEntries do
		values[entry.Path] = getValue(entry)
	end
	return values
end
local loadedWith = snapshot() -- (SwingConfig's own numbers with the saved SwingTuning on top; AttackConfig's own)
local lastSaved = table.clone(loadedWith)
local attackDefaults = table.clone(loadedWith) -- (AttackConfig's own: the attack numbers Save prints are those that differ)
local edits = nil -- while showing the last saved tuning (A/B): your edits, to go back to

local registered = false
local rebuildToken = 0
local function registerAll()
	local map = {}
	for name, frames in SwingConfig.R15 do
		map[name] = SwingAnimations.Register(name, frames)
	end
	PickSwing.SetAnimations(map)
	registered = true
end
local function rebuildSoon()
	rebuildToken += 1
	local token = rebuildToken
	task.delay(REBUILD_AFTER, function()
		if token == rebuildToken then
			registerAll()
		end
	end)
end

local function heldTool(): Tool?
	local tool = player.Character and player.Character:FindFirstChild(PickSwing.ToolName)
	return if tool and tool:IsA("Tool") then tool else nil
end

-- The trail's numbers on the tool in your hand (the templates got theirs when they were built).
local function dressTrail()
	local tool = heldTool()
	local trail = tool and tool:FindFirstChild("SwingTrail", true)
	if trail and trail:IsA("Trail") then
		local settings = SwingConfig.Trail
		trail.Lifetime = settings.Lifetime
		trail.Transparency = NumberSequence.new(settings.Transparency[1], settings.Transparency[2])
		trail.WidthScale = NumberSequence.new(settings.WidthScale[1], settings.WidthScale[2])
	end
end

local refreshSliders -- (set below)
local syncServerSoon -- (set below)
-- (a set of values, the swing's and the attacks' ("Attack:..."), each to its own config)
local function applyAll(values, posesToo: boolean)
	local swing, attacks, reveal = {}, {}, {}
	for path, number in values do
		if string.sub(path, 1, #ATTACK_PREFIX) == ATTACK_PREFIX then
			attacks[string.sub(path, #ATTACK_PREFIX + 1)] = number
		elseif string.sub(path, 1, #REVEAL_PREFIX) == REVEAL_PREFIX then
			reveal[string.sub(path, #REVEAL_PREFIX + 1)] = number
		else
			swing[path] = number
		end
	end
	AttackConfig.TuningSet(attacks)
	RouletteConfig.TuningSet(reveal)
	values = swing
	SwingConfig.Apply(values)
	dressTrail()
	if syncServerSoon then
		syncServerSoon()
	end
	if posesToo then
		rebuildSoon()
	end
	if refreshSliders then
		refreshSliders()
	end
end

local function differs(a, b): boolean
	return math.abs(a - b) > 1e-9
end

-- The UI -------------------------------------------------------------------------------------------------------------

local gui = Instance.new("ScreenGui")
gui.Name = "SwingLab"
gui.ResetOnSpawn = false
gui.DisplayOrder = 31
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Enabled = false
gui.Parent = player:WaitForChild("PlayerGui")

local function corner(parent: Instance)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 6)
	c.Parent = parent
end
local function label(props): TextLabel
	local item = Instance.new("TextLabel")
	item.BackgroundTransparency = 1
	item.Font = LOOK.Font
	item.TextColor3 = LOOK.Text
	item.TextSize = 15
	item.TextXAlignment = Enum.TextXAlignment.Left
	item.TextTruncate = Enum.TextTruncate.AtEnd
	for key, value in props do
		item[key] = value
	end
	return item
end
local function button(text: string, color: Color3?, props): TextButton
	local item = Instance.new("TextButton")
	item.BackgroundColor3 = color or LOOK.Field
	item.Font = LOOK.Font
	item.TextColor3 = LOOK.Text
	item.TextSize = 14
	item.Text = text
	item.AutoButtonColor = true
	for key, value in props or {} do
		item[key] = value
	end
	corner(item)
	return item
end

local panel = Instance.new("Frame")
panel.Name = "Panel"
panel.Position = UDim2.fromOffset(8, 60)
panel.Size = UDim2.new(0, WIDTH, 1, -120)
panel.BackgroundColor3 = LOOK.Background
panel.BackgroundTransparency = 0.05
panel.Parent = gui
corner(panel)
local padding = Instance.new("UIPadding")
padding.PaddingTop, padding.PaddingBottom = UDim.new(0, 6), UDim.new(0, 6)
padding.PaddingLeft, padding.PaddingRight = UDim.new(0, 8), UDim.new(0, 8)
padding.Parent = panel

label({ Name = "Title", Text = "SWING LAB", TextSize = 20, TextColor3 = ACCENT, Size = UDim2.new(1, -40, 0, 28), Parent = panel })
local closeButton = button("X", LOOK.Bad, { Name = "Close", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.fromOffset(32, 28), Parent = panel })

-- one row of controls at y, sharing the width
local function row(y: number, items)
	local count = #items
	for index, item in items do
		item.Position = UDim2.new((index - 1) / count, if index > 1 then 2 else 0, 0, y)
		item.Size = UDim2.new(1 / count, if index > 1 then -2 else -2, 0, ROW - 4)
		item.Parent = panel
	end
end

local tierPrev = button("<", nil, { Name = "TierPrev" })
local tierText = label({ Name = "Tier", TextXAlignment = Enum.TextXAlignment.Center })
local tierNext = button(">", nil, { Name = "TierNext" })
tierPrev.Position, tierPrev.Size, tierPrev.Parent = UDim2.fromOffset(0, 34), UDim2.fromOffset(30, ROW - 4), panel
tierNext.AnchorPoint, tierNext.Position, tierNext.Size, tierNext.Parent = Vector2.new(1, 0), UDim2.new(1, 0, 0, 34), UDim2.fromOffset(30, ROW - 4), panel
tierText.Position, tierText.Size, tierText.Parent = UDim2.fromOffset(34, 34), UDim2.new(1, -68, 0, ROW - 4), panel

local familyPrev = button("<", nil, { Name = "FamilyPrev" })
local familyText = label({ Name = "Family", TextXAlignment = Enum.TextXAlignment.Center })
local familyNext = button(">", nil, { Name = "FamilyNext" })
familyPrev.Position, familyPrev.Size, familyPrev.Parent = UDim2.fromOffset(0, 34 + ROW), UDim2.fromOffset(30, ROW - 4), panel
familyNext.AnchorPoint, familyNext.Position, familyNext.Size, familyNext.Parent = Vector2.new(1, 0), UDim2.new(1, 0, 0, 34 + ROW), UDim2.fromOffset(30, ROW - 4), panel
familyText.Position, familyText.Size, familyText.Parent = UDim2.fromOffset(34, 34 + ROW), UDim2.new(1, -68, 0, ROW - 4), panel

local variantPrev = button("<", nil, { Name = "VariantPrev" })
local variantText = label({ Name = "Variant", TextXAlignment = Enum.TextXAlignment.Center })
local variantNext = button(">", nil, { Name = "VariantNext" })
variantPrev.Position, variantPrev.Size, variantPrev.Parent = UDim2.fromOffset(0, 34 + ROW * 2), UDim2.fromOffset(30, ROW - 4), panel
variantNext.AnchorPoint, variantNext.Position, variantNext.Size, variantNext.Parent = Vector2.new(1, 0), UDim2.new(1, 0, 0, 34 + ROW * 2), UDim2.fromOffset(30, ROW - 4), panel
variantText.Position, variantText.Size, variantText.Parent = UDim2.fromOffset(34, 34 + ROW * 2), UDim2.new(1, -68, 0, ROW - 4), panel

local tapOnce = button("Tap", LOOK.Card, { Name = "Tap" })
local tap3 = button("3/s", LOOK.Card, { Name = "Tap3" })
local tap6 = button("6/s", LOOK.Card, { Name = "Tap6" })
local tap10 = button("10/s", LOOK.Card, { Name = "Tap10" })
local tapStop = button("Stop", LOOK.Card, { Name = "TapStop" })
row(34 + ROW * 3, { tapOnce, tap3, tap6, tap10, tapStop })

local finalBlow = button("Final blow", LOOK.Card, { Name = "FinalBlow" })
local slowMo = button("Slow-mo", LOOK.Card, { Name = "SlowMo" })
local abButton = button("A/B", LOOK.Card, { Name = "AB" })
local resetButton = button("Reset", LOOK.Card, { Name = "Reset" })
local saveButton = button("Save", Color3.fromRGB(60, 140, 70), { Name = "Save" })
row(34 + ROW * 4, { finalBlow, slowMo, abButton, resetButton, saveButton })

-- the building attacks: each building's next attack now, and slow motion
local NOW = {
	{ "Pick now", "IcePickPost", "Ice Pick Post" }, { "Lamp now", "HeatLamp", "Heat Lamp" }, { "Mill now", "ChiselMill", "Chisel Mill" },
	{ "Drill now", "IceDrill", "Ice Drill" }, { "Crane now", "WreckingCrane", "Wrecking Crane" },
	{ "Turret now", "FlamethrowerTurret", "Flamethrower Turret" }, { "Pump now", "LavaPump", "Lava Pump" },
	{ "Mirror now", "SunMirrorTower", "Sun Mirror Tower" },
}
local nowButtons = {}
for _, item in NOW do
	table.insert(nowButtons, { button(item[1], LOOK.Card, { Name = string.gsub(item[1], " ", "") }), item[2], item[3] })
end
local attacksSlow = button("Attacks 0.25x", LOOK.Card, { Name = "AttacksSlow" })
row(34 + ROW * 5, { nowButtons[1][1], nowButtons[2][1], nowButtons[3][1], nowButtons[4][1], nowButtons[5][1] })
row(34 + ROW * 6, { nowButtons[6][1], nowButtons[7][1], nowButtons[8][1], attacksSlow })

-- the reveal's ladder climb: the climb to a rung, and which sound set it plays
local climbButtons = {}
for rung = 1, #RouletteConfig.Ladder do
	climbButtons[rung] = button(`Climb {rung}`, LOOK.Card, { Name = `Climb{rung}` })
end
local climbSounds = button("Sounds: chosen", LOOK.Card, { Name = "ClimbSounds" })
row(34 + ROW * 7, { climbButtons[1], climbButtons[2], climbButtons[3], climbButtons[4] })
row(34 + ROW * 8, { climbButtons[5], climbButtons[6], climbButtons[7], climbSounds })

local TOP = 34 + ROW * 9 -- (below the buttons: the status line, then the sliders)
local status = label({ Name = "Status", Text = "", TextColor3 = LOOK.Muted, TextSize = 14, Position = UDim2.fromOffset(0, TOP), Size = UDim2.new(1, 0, 0, 20), Parent = panel })
local function say(text: string, good: boolean?)
	status.Text = text
	status.TextColor3 = if good == nil then LOOK.Muted elseif good then LOOK.Good else LOOK.Bad
end

local list = Instance.new("ScrollingFrame")
list.Name = "Sliders"
list.Position = UDim2.fromOffset(0, TOP + 24)
list.Size = UDim2.new(1, 0, 1, -(TOP + 24))
list.BackgroundTransparency = 1
list.BorderSizePixel = 0
list.ScrollBarThickness = 6
list.AutomaticCanvasSize = Enum.AutomaticSize.Y
list.CanvasSize = UDim2.new()
list.Selectable = false -- (a scroll list with buttons in it: the D-pad goes to its buttons)
list.Parent = panel
local layout = Instance.new("UIListLayout")
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Padding = UDim.new(0, 2)
layout.Parent = list

-- The held tool, its family and the variant forced ----------------------------------------------------------------

local function heldTier(): number?
	local tool = heldTool()
	local tier = tool and tool:GetAttribute("Tier")
	return if type(tier) == "number" then tier else nil
end
local function heldFamily(): string
	local tool = heldTool()
	local family = tool and tool:GetAttribute("Family")
	return if type(family) == "string" and SwingConfig.Families[family] then family else "Pick"
end
local function toolName(tier: number?): string
	if not tier then
		return "no tool"
	end
	local info = UpgradeConfig.Tools[tier]
	if info then
		return info.Name
	end
	for _, tool in UpgradeConfig.ExclusiveTools do
		if tool.Tier == tier then
			return tool.Name
		end
	end
	return "?"
end

local forced: string? = nil

local function run(actionId: string, args)
	local ok, reply = pcall(remote.InvokeServer, remote, "Run", { Action = actionId, Target = player.UserId, Args = args or {}, Confirmed = true })
	if not ok or type(reply) ~= "table" then
		say("No answer from the server", false)
		return false
	end
	say(tostring(reply.message or ""), reply.ok == true)
	return reply.ok == true
end

-- The Rhythm Streak's server numbers (the Tunables with Server = true: the server counts the streak and applies its
-- damage) go to the server too (debug SwingLabStreak, Studio only), 0.2 s after a slider stops.
local serverSoon = nil
syncServerSoon = function()
	if serverSoon then
		task.cancel(serverSoon)
	end
	serverSoon = task.delay(0.2, function()
		serverSoon = nil
		local values = {}
		for _, entry in SwingConfig.Tunables do
			if entry.Server then
				values[entry.Path] = SwingConfig.Get(entry.Path)
			end
		end
		run("SwingLabStreak", { Tuning = HttpService:JSONEncode(values) })
	end)
end

local buildSliders -- (set below)
local shownFamily: string? = nil
local function refreshHeader()
	local tier = heldTier()
	local family = heldFamily()
	tierText.Text = if tier then `Tier {tier}: {toolName(tier)}` else "Tier: no tool held"
	local _, blend = SwingConfig.Swing(family, tier or 1)
	familyText.Text = string.format("%s (heavy set %d%%)", family, math.floor(blend * 100 + 0.5))
	variantText.Text = `Variant: {forced or "they take turns"}`
	if family ~= shownFamily then
		shownFamily = family
		if forced and not table.find(SwingConfig.Families[family].Variants, forced) then
			forced = nil
			PickSwing.ForceVariant(nil)
			variantText.Text = "Variant: they take turns"
		end
		buildSliders()
	end
end

local function setTier(tier: number)
	tier = math.clamp(tier, 1, #UpgradeConfig.Tools + #UpgradeConfig.ExclusiveTools)
	run("SwingLabTool", { Tier = tier })
end
tierPrev.Activated:Connect(function()
	setTier((heldTier() or 1) - 1)
end)
tierNext.Activated:Connect(function()
	setTier((heldTier() or 0) + 1)
end)

-- the family's tier nearest the one held
local function stepFamily(direction: number)
	local order = SwingConfig.FamilyOrder
	local index = table.find(order, heldFamily()) or 1
	local wanted = order[(index - 1 + direction) % #order + 1]
	local current = heldTier() or 1
	local best, bestGap = nil, math.huge
	for tier, info in UpgradeConfig.Tools do
		if info.Family == wanted and math.abs(tier - current) < bestGap then
			best, bestGap = tier, math.abs(tier - current)
		end
	end
	if best then
		setTier(best)
	end
end
familyPrev.Activated:Connect(function()
	stepFamily(-1)
end)
familyNext.Activated:Connect(function()
	stepFamily(1)
end)

local function stepVariant(direction: number)
	local variants = SwingConfig.Families[heldFamily()].Variants
	local index = if forced then table.find(variants, forced) or 0 else 0 -- (0: they take turns)
	index = (index + direction) % (#variants + 1)
	forced = if index == 0 then nil else variants[index]
	PickSwing.ForceVariant(forced)
	refreshHeader()
end
variantPrev.Activated:Connect(function()
	stepVariant(-1)
end)
variantNext.Activated:Connect(function()
	stepVariant(1)
end)

-- Taps ---------------------------------------------------------------------------------------------------------------

local tapLoop = 0
local function tapNow()
	local tapInput = player.PlayerScripts:FindFirstChild("TapInput")
	local videoTap = tapInput and tapInput:FindFirstChild("VideoTap")
	if videoTap then
		videoTap:Fire(nil)
	else
		say("TapInput's VideoTap isn't there", false)
	end
end
local function tapAt(rate: number?)
	tapLoop += 1
	local token = tapLoop
	if not rate then
		return
	end
	say(`Tapping {rate} a second (Stop to end)`)
	task.spawn(function()
		while tapLoop == token and gui.Enabled do
			tapNow()
			task.wait(1 / rate)
		end
	end)
end
tapOnce.Activated:Connect(function()
	tapAt(nil)
	tapNow()
end)
tap3.Activated:Connect(function()
	tapAt(3)
end)
tap6.Activated:Connect(function()
	tapAt(6)
end)
tap10.Activated:Connect(function()
	tapAt(10)
end)
tapStop.Activated:Connect(function()
	tapAt(nil)
	say("Stopped")
end)
finalBlow.Activated:Connect(function()
	tapAt(nil)
	if run("SwingLabFinalBlow") then
		task.wait(0.3) -- (the plot's AwaitTap on its way)
		tapNow()
	end
end)

for _, item in nowButtons do
	item[1].Activated:Connect(function()
		if BuildingAttacks.FireNow(item[2]) then
			say(`{item[3]}: attacking now (the block must be there, the buildings dealing damage)`)
		else
			say(`No {item[3]} on your plot: debug "Building attacks: show all"`, false)
		end
	end)
end
local attacksSlowOn = false
attacksSlow.Activated:Connect(function()
	attacksSlowOn = not attacksSlowOn
	BuildingAttacks.SetTimeScale(if attacksSlowOn then 0.25 else 1)
	attacksSlow.BackgroundColor3 = if attacksSlowOn then ACCENT else LOOK.Card
	say(if attacksSlowOn then "Building attacks: 0.25x" else "Building attacks: normal speed")
end)

local CLIMB_SOUNDS = { "Chosen", "A", "B" }
local climbSoundIndex = 1
climbSounds.Activated:Connect(function()
	climbSoundIndex = climbSoundIndex % #CLIMB_SOUNDS + 1
	local set = CLIMB_SOUNDS[climbSoundIndex]
	climbSounds.Text = `Sounds: {string.lower(set)}`
	climbSounds.BackgroundColor3 = if set == "Chosen" then LOOK.Card else ACCENT
	say(`The climb plays sound set {set}` .. (if set == "Chosen" then " (AudioConfig.Roulette.Climb)" else ""))
end)
for rung, item in climbButtons do
	item.Activated:Connect(function()
		run("LadderClimb", { Rung = tostring(rung), Sounds = CLIMB_SOUNDS[climbSoundIndex], Reduced = "Off" })
	end)
end

local slow = false
slowMo.Activated:Connect(function()
	slow = not slow
	PickSwing.SetTimeScale(if slow then 0.25 else 1)
	slowMo.BackgroundColor3 = if slow then ACCENT else LOOK.Card
	say(if slow then "Slow motion: 0.25x" else "Normal speed")
end)

-- Sliders ------------------------------------------------------------------------------------------------------------

local function shown(entry, value: number): string
	if entry.Unit == "s" then
		return string.format("%d ms", math.floor(value * 1000 + 0.5))
	elseif entry.Unit == "x" then
		return string.format("x%.2f", value)
	elseif entry.Unit == "studs" then
		return string.format("%.2f studs", value)
	elseif entry.Unit == "deg" then
		return string.format("%d deg", math.floor(value + 0.5))
	elseif entry.Step >= 1 then
		return tostring(math.floor(value + 0.5))
	end
	return string.format("%.2f", value)
end

local sliders = {} -- { entry, set(value) }
local contactLine: TextLabel? = nil
local function updateContact()
	if contactLine then
		local family = SwingConfig.Families[heldFamily()]
		local tool = heldTool()
		local tier = tool and tool:GetAttribute("Tier") or 1
		contactLine.Text = string.format("contact at %d ms (tier 1), %d ms at this tier, %d at tier 18; whole swing %d ms",
			math.floor(family.ImpactAt * 1000 + 0.5), math.floor(family.ImpactAt * SwingRules.Curve(tier).Playback * 1000 + 0.5),
			math.floor(family.ImpactAt * SwingRules.Curve(18).Playback * 1000 + 0.5), math.floor(family.Length * 1000 + 0.5))
	end
end
refreshSliders = function()
	for _, slider in sliders do
		slider.set(getValue(slider.entry) or slider.entry.Min, true)
	end
	updateContact()
end

local dragging = nil -- the slider being dragged: { track, entry, set }
local function makeSlider(entry, order: number)
	local holder = Instance.new("Frame")
	holder.Name = entry.Path
	holder.LayoutOrder = order
	holder.Size = UDim2.new(1, -8, 0, 44)
	holder.BackgroundColor3 = LOOK.Card
	holder.Parent = list
	corner(holder)
	local name = label({ Text = entry.Label, Position = UDim2.fromOffset(8, 2), Size = UDim2.new(0.6, -8, 0, 18), Parent = holder })
	local value = label({ Name = "Value", Text = "", TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.new(0.6, 0, 0, 2), Size = UDim2.new(0.4, -8, 0, 18), Parent = holder })
	local minus = button("-", LOOK.Field, { Name = "Minus", Position = UDim2.fromOffset(6, 22), Size = UDim2.fromOffset(24, 18), Parent = holder })
	local plus = button("+", LOOK.Field, { Name = "Plus", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -6, 0, 22), Size = UDim2.fromOffset(24, 18), Parent = holder })
	local track = Instance.new("TextButton") -- (a button: a click or a drag on it sets the value)
	track.Name = "Track"
	track.Text = ""
	track.AutoButtonColor = false
	track.BackgroundColor3 = LOOK.Field
	track.Position = UDim2.fromOffset(36, 27)
	track.Size = UDim2.new(1, -72, 0, 8)
	track.Selectable = false
	track.Parent = holder
	corner(track)
	local fill = Instance.new("Frame")
	fill.BackgroundColor3 = ACCENT
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(0, 1)
	fill.Parent = track
	corner(fill)
	local current = getValue(entry) or entry.Min
	local function set(number: number, quiet: boolean?)
		number = math.clamp(number, entry.Min, entry.Max)
		number = entry.Min + math.floor((number - entry.Min) / entry.Step + 0.5) * entry.Step
		number = math.clamp(number, entry.Min, entry.Max)
		current = number
		fill.Size = UDim2.fromScale((number - entry.Min) / (entry.Max - entry.Min), 1)
		local changed = differs(number, loadedWith[entry.Path])
		value.Text = shown(entry, number) .. (if changed then " *" else "")
		value.TextColor3 = if changed then ACCENT else LOOK.Text
		if quiet then
			return
		end
		if entry.Attack then
			if differs(number, getValue(entry) or number) then
				AttackConfig.TuningSet({ [entry.Real] = number })
			end
			return
		end
		if entry.Reveal then
			if differs(number, getValue(entry) or number) then
				RouletteConfig.TuningSet({ [entry.Real] = number })
			end
			return
		end
		if differs(number, SwingConfig.Get(entry.Path) or number) then
			SwingConfig.Apply({ [entry.Path] = number })
			if entry.Group == "Trail" then
				dressTrail()
			end
			if entry.Poses then
				rebuildSoon()
			end
			if entry.Server then
				syncServerSoon()
			end
			updateContact()
		end
	end
	set(current, true)
	minus.Activated:Connect(function()
		set(current - entry.Step)
	end)
	plus.Activated:Connect(function()
		set(current + entry.Step)
	end)
	local function fromX(x: number)
		local share = math.clamp((x - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
		set(entry.Min + (entry.Max - entry.Min) * share)
	end
	track.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = { fromX = fromX }
			fromX(input.Position.X)
		end
	end)
	table.insert(sliders, { entry = entry, set = set })
end

local GROUPS = SwingConfig.LabGroups -- (the Juice groups too: SwingConfig.Juice)
buildSliders = function()
	for _, child in list:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	table.clear(sliders)
	contactLine = nil
	local family = heldFamily()
	local order = 0
	for _, group in GROUPS do
		order += 1
		label({ Name = group, Text = string.upper(group) .. (if group == "Timing" or group == "Body" or group == "Hit" then ` ({family})` else ""), TextColor3 = ACCENT,
			LayoutOrder = order, Size = UDim2.new(1, -8, 0, 22), Parent = list })
		if group == "Timing" then
			order += 1
			contactLine = label({ Name = "Contact", Text = "", TextColor3 = LOOK.Muted, TextSize = 13, LayoutOrder = order, Size = UDim2.new(1, -8, 0, 18), Parent = list })
		end
		for _, entry in SwingConfig.Tunables do
			if entry.Group == group and (entry.Family == nil or entry.Family == family) then
				order += 1
				makeSlider(entry, order)
			end
		end
	end
	-- the building attacks: the crane's, the turret's, its fire's (AttackConfig.LabSubs)
	order += 1
	label({ Name = "Attacks", Text = string.upper(AttackConfig.LabGroup), TextColor3 = ACCENT, LayoutOrder = order, Size = UDim2.new(1, -8, 0, 22), Parent = list })
	for _, item in AttackConfig.LabSubs do
		local sub = item[1]
		order += 1
		label({ Name = "Attacks" .. sub, Text = item[2], TextColor3 = LOOK.Muted,
			LayoutOrder = order, Size = UDim2.new(1, -8, 0, 20), Parent = list })
		for _, entry in attackEntries do
			if entry.Sub == sub then
				order += 1
				makeSlider(entry, order)
			end
		end
	end
	-- the reveal's ladder climb (RouletteConfig.LabSubs)
	order += 1
	label({ Name = "Reveal", Text = string.upper(RouletteConfig.LabGroup), TextColor3 = ACCENT, LayoutOrder = order, Size = UDim2.new(1, -8, 0, 22), Parent = list })
	for _, item in RouletteConfig.LabSubs do
		local sub = item[1]
		order += 1
		label({ Name = "Reveal" .. sub, Text = item[2], TextColor3 = LOOK.Muted,
			LayoutOrder = order, Size = UDim2.new(1, -8, 0, 20), Parent = list })
		for _, entry in revealEntries do
			if entry.Sub == sub then
				order += 1
				makeSlider(entry, order)
			end
		end
	end
	updateContact()
end

UserInputService.InputChanged:Connect(function(input)
	if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
		dragging.fromX(input.Position.X)
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		dragging = nil
	end
end)

-- A/B, Reset, Save ---------------------------------------------------------------------------------------------------

local function abLabel()
	abButton.Text = if edits then "B: saved" else "A/B"
	abButton.BackgroundColor3 = if edits then ACCENT else LOOK.Card
end
abButton.Activated:Connect(function()
	if edits then
		applyAll(edits, true)
		edits = nil
		say("A: your edits")
	else
		edits = snapshot()
		applyAll(lastSaved, true)
		say("B: the last saved tuning")
	end
	abLabel()
end)
resetButton.Activated:Connect(function()
	edits = nil
	abLabel()
	applyAll(loadedWith, true)
	say("Back to the tuning the game loaded with")
end)
saveButton.Activated:Connect(function()
	if edits then
		say("Showing B (the last saved): press A/B first", false)
		return
	end
	local values, count = {}, 0
	for _, entry in SwingConfig.Tunables do
		local number = SwingConfig.Get(entry.Path)
		if number and differs(number, SwingConfig.Defaults[entry.Path]) then
			values[entry.Path] = number
			count += 1
		end
	end
	-- the building attacks' changes: printed, ready to paste into AttackConfig (Swing.* and Stream.* in Timings, Fire.* in Fire)
	local attackLines = {}
	for _, entry in attackEntries do
		local number = getValue(entry)
		if number and differs(number, attackDefaults[entry.Path]) then
			table.insert(attackLines, string.format("%s = %s", entry.Real, tostring(math.floor(number * 1000 + 0.5) / 1000)))
		end
	end
	if #attackLines > 0 then
		print("[SwingLab] Building attacks tuned (AttackConfig Timings and Fire): " .. table.concat(attackLines, ", "))
	end
	-- the ladder climb's changes: printed, ready to paste into RouletteConfig (Climb.*, Timing.Land, Ladder.N.Colour)
	for _, entry in revealEntries do
		local number = getValue(entry)
		if number and differs(number, attackDefaults[entry.Path]) then
			table.insert(attackLines, string.format("%s = %s", entry.Real, tostring(math.floor(number * 1000 + 0.5) / 1000)))
			print(string.format("[SwingLab] Ladder climb tuned (RouletteConfig): %s = %s", entry.Real, tostring(math.floor(number * 1000 + 0.5) / 1000)))
		end
	end
	-- (an empty table encodes as [], which the server reads as an empty list: still no numbers)
	if run("SwingLabSave", { Tuning = HttpService:JSONEncode(values) }) then
		lastSaved = snapshot()
		say(`Saved {count} number(s): run python tools/swing_lab_save.py` .. (if #attackLines > 0 then `; {#attackLines} attack number(s) in Output` else ""), true)
	end
end)

-- Opening ------------------------------------------------------------------------------------------------------------

local function setOpen(open: boolean)
	gui.Enabled = open
	if open then
		if not registered then
			registerAll()
		end
		shownFamily = nil
		refreshHeader()
		say("F4 closes the Lab; tap the ice or use the buttons")
	else
		tapAt(nil)
	end
end
closeButton.Activated:Connect(function()
	setOpen(false)
end)
UserInputService.InputBegan:Connect(function(input, processed)
	if not processed and input.KeyCode == Enum.KeyCode.F4 and player:GetAttribute("DebugAccess") == true then
		setOpen(not gui.Enabled)
	end
end)
ReplicatedStorage:WaitForChild("GameEvent").OnClientEvent:Connect(function(kind)
	if kind == "OpenSwingLab" then
		setOpen(true)
	end
end)

-- the header follows the tool in your hand
task.spawn(function()
	while true do
		task.wait(0.25)
		if gui.Enabled then
			refreshHeader()
		end
	end
end)
local function watchCharacter(character: Model)
	character.ChildAdded:Connect(function(child)
		if child.Name == PickSwing.ToolName then
			task.defer(dressTrail)
		end
	end)
end
player.CharacterAdded:Connect(watchCharacter)
if player.Character then
	watchCharacter(player.Character)
end
