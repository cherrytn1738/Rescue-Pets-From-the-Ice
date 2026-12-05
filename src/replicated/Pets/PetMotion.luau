--[[
PetMotion (client): the big Legendary and Mythic pets' idle and moving animations (docs/GAME_DESIGN.md, "Pets"),
made from gentle sine waves on their joints instead of keyframed clips. Same shape as PetAnimator, so PetFollow and
RescueMoment drive either:

  local motion = PetMotion.new(model, creatureId)  -- a model from PetLooks.Build (a template with Joints)
  motion:Play("Idle" | "Hop" | "Cheer" | "Flourish", loop, fade)  -- Hop = moving; Flourish: the grand reveal's, once
  motion.OnSlam = function() end  -- the Titan's fists hitting the ground in its flourish (the snow burst)
  motion:Step(dt)
  motion.OnStep = function(side) end  -- the Titan's foot coming down while walking ("L" / "R"): the ground puff

Profiles (by creature id):
  Flyer   (Frost Wyrm, Blizzard Phoenix): hovers with a slow bob; wings flap (faster while moving), the tail sways,
          the neck and head bob; Cheer: big flaps, the head thrown up, the jaw open
  Kitsune (Aurora Kitsune): floats and drifts; the paws paddle slowly; the nine tails ripple one after another;
          Cheer: a bounce, every tail fanned up
  Titan   (Glacier Titan): breathes, the arms sway, the head looks round; walking stomps (heavy steps, the body
          dips on each one, the arms swing); Cheer: fists up, a roar
Flourish (the grand reveal, FLOURISH seconds, then back to Idle): the Frost Wyrm spreads its wings wide and roars; the
Blizzard Phoenix flares its wings up and fans its tail; the Aurora Kitsune fans its nine tails out like a peacock and
lifts its head; the Glacier Titan raises both fists high and slams them down (OnSlam at SLAM_AT s) with a roar.
Joints turn about the model's own axes (the templates' joints are unrotated): X pitches, Y turns, Z rolls. A joint
on the left or right gets its side from where it sits (its X), so both wings flap up together.
]]
local PetMotion = {}
PetMotion.__index = PetMotion

local PROFILE = {
	FrostDragonHatchling = "Flyer",
	SnowPhoenix = "Flyer",
	AuroraFox = "Kitsune",
	SpiritWhale = "Titan",
}

local FLOURISH = 2.4 -- seconds
local SLAM_AT = 1.0 -- the Titan's fists hit the ground (AudioConfig.Grand.TitanSlamAt: its voice's boom)

local rad = math.rad
local sin = math.sin

function PetMotion.new(model: Model, creatureId: string)
	local self = setmetatable({}, PetMotion)
	self.Model = model
	self.Profile = PROFILE[creatureId] or "Flyer"
	self.CreatureId = creatureId
	self.Motors, self.Side = {}, {}
	local root = model.PrimaryPart
	for _, m in model:WaitForChild("Joints"):GetChildren() do
		if m:IsA("Motor6D") then
			self.Motors[m.Name] = m
			local part = m.Part1
			local x = if part and root then root.CFrame:PointToObjectSpace(part.Position).X else 0
			self.Side[m.Name] = if x > 0.05 then 1 elseif x < -0.05 then -1 else 0
		end
	end
	self.Time = math.random() * 3
	self.Speed = 1
	self.Clip, self.Loop, self.ClipTime = "Idle", true, 0
	self.Blend = { Idle = 1, Hop = 0, Cheer = 0, Flourish = 0 }
	self.Fade = 0.25
	self.Height = (model:GetAttribute("Height") or 6) * model:GetScale()
	self.lastStep = 0
	return self
end

function PetMotion:Play(name: string, loop: boolean, fade: number?)
	self.Clip, self.Loop, self.ClipTime = name, loop, 0
	self.Fade = math.max(fade or 0.25, 0.05)
	self.slammed = false
	return if name == "Cheer" then 1.4 elseif name == "Flourish" then FLOURISH else 1
end

-- The flourish's envelope at clip time t: up over 0.35 s, held, down over the last 0.5 s
local function envelope(t: number): number
	local up = math.clamp(t / 0.35, 0, 1)
	local down = math.clamp((FLOURISH - t) / 0.5, 0, 1)
	up = up * up * (3 - 2 * up)
	return math.min(up, down * down * (3 - 2 * down))
end

-- How much of each clip shows now (they cross-fade).
function PetMotion:_blend(dt: number)
	local k = math.min(1, dt / self.Fade)
	for name, w in self.Blend do
		local want = if name == self.Clip then 1 else 0
		self.Blend[name] = w + (want - w) * k
	end
	if self.Clip == "Cheer" and not self.Loop and self.ClipTime > 1.4 then
		self.Clip, self.Loop = "Idle", true
	end
	if self.Clip == "Flourish" and self.ClipTime > FLOURISH then
		self.Clip, self.Loop = "Idle", true
	end
end

local function set(self, name: string, cf: CFrame)
	local m = self.Motors[name]
	if m then
		m.Transform = cf
	end
end

local function angles(p: number, y: number, r: number): CFrame
	return CFrame.Angles(rad(p), rad(y), rad(r))
end

function PetMotion:_flyer(t: number, idle: number, move: number, cheer: number, flourish: number)
	local h = self.Height
	local phoenix = self.CreatureId == "SnowPhoenix"
	local f = flourish * envelope(self.ClipTime)
	local flap = t * (2.6 + 1.6 * move + 1.2 * cheer)
	local amp = (22 + 14 * move + 20 * cheer) * (1 - f * (if phoenix then 0.6 else 0.85))
	local bob = sin(t * 1.7) * h * 0.035 + sin(flap) * h * 0.02 + f * h * 0.04
	set(self, "body", CFrame.new(0, bob, 0) * angles(-3 * move + 2 * sin(t * 1.7) - 6 * cheer - 10 * f, 0, 0))
	-- the flourish: the wings spread wide (the Wyrm) or flared up high (the Phoenix), the head thrown up, the jaw open
	local spread = if phoenix then 62 else 48
	for name, side in self.Side do
		if string.match(name, "^wing[LR]$") then
			set(self, name, angles(0, 0, side * (amp * sin(flap) + spread * f)))
		elseif string.match(name, "^wing[LR]2$") then
			set(self, name, angles(0, 0, side * (amp * 0.6 * sin(flap - 0.7) + spread * 0.5 * f)))
		end
	end
	set(self, "neck", angles(4 * sin(t * 1.7 + 1) + 10 * cheer + 14 * f, 0, 0))
	set(self, "head", angles(-3 * sin(t * 1.7 + 1.4) - 16 * cheer - 22 * f, 6 * sin(t * 0.6) * (1 - f), 0))
	set(self, "jaw", angles(-(4 + 4 * sin(t * 0.8)) - 24 * cheer - 30 * f, 0, 0))
	for k = 1, 3 do
		-- (the Phoenix's tail fans up and out in its flourish)
		local fan = if phoenix then f else f * 0.3
		set(self, "tail" .. k, angles(3 * sin(t * 1.3 - k * 0.8) - 22 * fan, 9 * sin(t * 1.1 - k * 0.7) * (1 - fan) + 10 * fan * (k - 2), 0))
	end
	for _, leg in { "legFL", "legFR", "legBL", "legBR" } do
		set(self, leg, angles(6 * sin(t * 1.7 + 0.5) - 10 * move, 0, 0))
	end
end

function PetMotion:_kitsune(t: number, idle: number, move: number, cheer: number, flourish: number)
	local h = self.Height
	local f = flourish * envelope(self.ClipTime)
	local bob = sin(t * 1.4) * h * 0.03 + cheer * math.abs(sin(t * 6)) * h * 0.05 + f * h * 0.04
	set(self, "body", CFrame.new(0, bob, 0) * angles(2 * sin(t * 1.4) - 5 * move - 6 * f, 4 * sin(t * 0.5) * (1 - f), 2 * sin(t * 0.7)))
	set(self, "head", angles(-3 * sin(t * 1.4 + 0.8) - 10 * cheer - 20 * f, 8 * sin(t * 0.45) * (1 - f), 4 * sin(t * 0.9)))
	local paddle = t * (1.6 + 3 * move)
	set(self, "legFL", angles(14 * sin(paddle) * (0.5 + move), 0, 0))
	set(self, "legFR", angles(14 * sin(paddle + math.pi) * (0.5 + move), 0, 0))
	set(self, "legBL", angles(12 * sin(paddle + math.pi) * (0.5 + move), 0, 0))
	set(self, "legBR", angles(12 * sin(paddle) * (0.5 + move), 0, 0))
	for i = 1, 9 do
		local phase = t * (1.3 + 0.6 * move) + i * 0.7
		local lift = -12 * cheer - 34 * f
		-- the flourish: the nine tails fan out like a peacock's (each turned out by its place in the row), rising
		local fan = (i - 5) * 14 * f
		set(self, "tail" .. i .. "a", angles(4 * sin(phase * 1.2) * (1 - f) + lift, 7 * sin(phase) * (1 - f) + fan, 0))
		set(self, "tail" .. i .. "b", angles(6 * sin(phase * 1.2 - 0.9) * (1 - f) + lift * 0.5, 12 * sin(phase - 0.9) * (1 - f) + fan * 0.5, 0))
	end
end

function PetMotion:_titan(t: number, idle: number, move: number, cheer: number, flourish: number)
	local h = self.Height
	-- the flourish: both fists rise high (to SLAM_AT), then slam down to the ground and stay a moment, the body dipping
	local ft = self.ClipTime
	local f = flourish * envelope(ft)
	local raise = math.clamp(ft / (SLAM_AT - 0.15), 0, 1)
	local slam = math.clamp((ft - (SLAM_AT - 0.15)) / 0.15, 0, 1)
	local arms = f * (-150 * raise * (1 - slam) + 35 * slam)
	if flourish > 0.5 and ft >= SLAM_AT and not self.slammed then
		self.slammed = true
		if self.OnSlam then
			self.OnSlam()
		end
	end
	local walk = t * 2.8 -- one step each pi
	local step = sin(walk)
	local dip = (1 - math.abs(sin(walk))) * h * 0.025 * move -- down as a foot lands
	local breathe = sin(t * 1.1)
	set(self, "body", CFrame.new(0, breathe * h * 0.008 * idle - dip - (f * slam * h * 0.05), 0) * angles(2 * breathe * idle + 5 * move - 8 * cheer + 12 * f * slam - 8 * f * raise * (1 - slam), 4 * step * move, 3 * step * move))
	set(self, "legL", angles(18 * step * move, 0, 0))
	set(self, "legR", angles(-18 * step * move, 0, 0))
	-- arms swing against the legs; Cheer: fists up
	local sway = 3 * sin(t * 1.1) * idle
	set(self, "armL", angles(-14 * step * move + sway - 70 * cheer + arms, 0, -10 * cheer * self.Side.armL))
	set(self, "armR", angles(14 * step * move + sway - 70 * cheer + arms, 0, -10 * cheer * self.Side.armR))
	set(self, "foreL", angles(-8 - 6 * move - 40 * cheer - 30 * f * (1 - slam), 0, 0))
	set(self, "foreR", angles(-8 - 6 * move - 40 * cheer - 30 * f * (1 - slam), 0, 0))
	set(self, "head", angles(3 * sin(t * 0.7) - 12 * cheer - 18 * f, 14 * sin(t * 0.35) * idle * (1 - f), 0))
	set(self, "jaw", angles(-(2 + 2 * sin(t * 0.9)) - 22 * cheer - 26 * f, 0, 0))
	-- a foot coming down: the ground puff (PetFollow)
	if move > 0.5 and self.OnStep then
		local n = math.floor(walk / math.pi)
		if n ~= self.lastStep then
			self.lastStep = n
			self.OnStep(if n % 2 == 0 then "L" else "R")
		end
	end
end

function PetMotion:Step(dt: number)
	dt *= self.Speed
	self.Time += dt
	self.ClipTime += dt
	self:_blend(dt)
	local b = self.Blend
	local t = self.Time
	if self.Profile == "Titan" then
		self:_titan(t, b.Idle, b.Hop, b.Cheer, b.Flourish)
	elseif self.Profile == "Kitsune" then
		self:_kitsune(t, b.Idle, b.Hop, b.Cheer, b.Flourish)
	else
		self:_flyer(t, b.Idle, b.Hop, b.Cheer, b.Flourish)
	end
end

return PetMotion
