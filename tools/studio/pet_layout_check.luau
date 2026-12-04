--[[
pet_layout_check.luau: checks that following pets stay out of your way (PetFollow, PetFade). Run it on the CLIENT of
a solo Play (execute_luau, datamodel Client) with your pets equipped (e.g. 7 Legendary and Mythic pets: debug GivePet,
then the Pets window's Equip Best), standing at your plot (debug SendHome). It moves the camera itself (Scriptable)
and gives it back. At each sample, every pet:
  - any of it within 4 studs of the camera: must be hidden (its LocalTransparencyModifier near 1);
  - across the camera's line to your avatar or your ice block: must be faded;
  - no part of it may overlap another pet's;
  - no part of it may sit inside the world: a visible part of the plots (walls, gate, stations), the plaza and its
    props, the Christmas decorations, the scenery or the showcase tower (floors and the ground left out: anything whose
    top is under the pet's feet + FLOOR_SLACK). Reported once per pet and thing, with how deep.
MODE "orbit": the camera goes round you at 16 angles, at 12.5 studs, in first person and at 30 studs, then a fast full
turn (and two samples once it settles). "walk_fixed": you walk round your ice block with the camera's turn fixed (the default camera); "walk_follow":
the camera stays behind you. "plaza": you stand at 48 spots round the plaza (rings 20-62 studs out), facing in and
out, the camera behind you. SETTLE: seconds at each camera angle or spot (0.35 = mid-move; 1.5 = settled). From MCP:
python tools/run_studio_script.py tools/studio/pet_layout_check.luau --client --prepend 'local MODE_OVERRIDE = "plaza"
local SETTLE_OVERRIDE = 1.5'.
Returns how many samples, how many pets were hidden or faded, and every problem.
]]
local MODE = MODE_OVERRIDE or "orbit"
local SETTLE = SETTLE_OVERRIDE or 0.35
local FLOOR_SLACK = 1.2 -- studs: a world part whose top is this close above the pet's lowest point is a floor
local WORLD_FOLDERS = { "Plots", "Plaza", "Christmas", "Scenery", "Showcase", "Lamps" }
local me = game.Players.LocalPlayer
local cam = workspace.CurrentCamera
local char = me.Character
local root = char.HumanoidRootPart
local head = char.Head
local hum = char:FindFirstChildOfClass("Humanoid")
local fx = workspace.ClientEffects
local view = workspace.ClientIce:FindFirstChild("IceView" .. tostring(me:GetAttribute("PlotIndex")))
local block = view and view:FindFirstChild("IceBlock")

local function pets()
	local list = {}
	for _, m in fx:GetChildren() do
		if m:IsA("Model") and string.sub(m.Name, 1, 4) == "Pet_" then
			local parts = {}
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") and d.Transparency < 1 then
					table.insert(parts, d)
				end
			end
			table.insert(list, { m = m, parts = parts, name = m.Name:gsub("Pet_" .. me.Name .. "_", "") })
		end
	end
	return list
end

local function slab(p, d, h, t0, t1)
	if math.abs(d) < 1e-6 then
		if p < -h or p > h then return nil end
		return t0, t1
	end
	local u0, u1 = (-h - p) / d, (h - p) / d
	if u0 > u1 then u0, u1 = u1, u0 end
	t0, t1 = math.max(t0, u0), math.min(t1, u1)
	if t0 > t1 then return nil end
	return t0, t1
end
local function segHits(a, b, part)
	local cf, half = part.CFrame, part.Size * 0.5
	local la = cf:PointToObjectSpace(a)
	local d = cf:PointToObjectSpace(b) - la
	local t0, t1 = slab(la.X, d.X, half.X, 0, 1)
	if not t0 then return false end
	t0, t1 = slab(la.Y, d.Y, half.Y, t0, t1)
	if not t0 then return false end
	t0 = slab(la.Z, d.Z, half.Z, t0, t1)
	return t0 ~= nil
end
local function dist(point, part)
	local half = part.Size * 0.5
	local p = part.CFrame:PointToObjectSpace(point)
	local q = Vector3.new(math.clamp(p.X, -half.X, half.X), math.clamp(p.Y, -half.Y, half.Y), math.clamp(p.Z, -half.Z, half.Z))
	return (p - q).Magnitude
end
-- OBB overlap (separating axis), shrunk a little (mesh boxes are loose)
local function obbOverlap(a, b)
	local ha, hb = a.Size * 0.45, b.Size * 0.45
	local A = { a.CFrame.RightVector, a.CFrame.UpVector, a.CFrame.LookVector }
	local B = { b.CFrame.RightVector, b.CFrame.UpVector, b.CFrame.LookVector }
	local t = b.Position - a.Position
	local axes = { A[1], A[2], A[3], B[1], B[2], B[3] }
	for i = 1, 3 do for j = 1, 3 do
		local c = A[i]:Cross(B[j])
		if c.Magnitude > 1e-4 then table.insert(axes, c.Unit) end
	end end
	local ea, eb = { ha.X, ha.Y, ha.Z }, { hb.X, hb.Y, hb.Z }
	for _, L in axes do
		local ra = math.abs(A[1]:Dot(L)) * ea[1] + math.abs(A[2]:Dot(L)) * ea[2] + math.abs(A[3]:Dot(L)) * ea[3]
		local rb = math.abs(B[1]:Dot(L)) * eb[1] + math.abs(B[2]:Dot(L)) * eb[2] + math.abs(B[3]:Dot(L)) * eb[3]
		if math.abs(t:Dot(L)) > ra + rb then return false end
	end
	return true
end
local function ltm(p)
	for _, part in p.parts do return part.LocalTransparencyModifier end
	return 0
end

local problems, samples, stats = {}, 0, { hidden = 0, faded = 0 }
local worldCheck -- (below)
local function sample(label)
	samples += 1
	local eye = cam.CFrame.Position
	local targets = { head.Position, root.Position }
	if block and (block.Position - root.Position).Magnitude < 60 then
		table.insert(targets, block.Position)
		table.insert(targets, block.Position + Vector3.new(0, block.Size.Y * 0.4, 0))
	end
	local list = pets()
	for _, p in list do
		local near, across = false, false
		for _, part in p.parts do
			if dist(eye, part) < 3.9 then near = true end
		end
		if not near then
			for _, t in targets do
				local stop = eye + (t - eye) * 0.97
				for _, part in p.parts do
					if segHits(eye, stop, part) then across = true break end
				end
				if across then break end
			end
		end
		local f = ltm(p)
		if near then stats.hidden += 1 end
		if across then stats.faded += 1 end
		if near and f < 0.85 then
			table.insert(problems, string.format("%s: %s within 4 studs of the camera but fade %.2f", label, p.name, f))
		elseif across and f < 0.6 then
			table.insert(problems, string.format("%s: %s across the view but fade %.2f", label, p.name, f))
		end
	end
	for i = 1, #list do
		for j = i + 1, #list do
			local a, b = list[i], list[j]
			if (a.m:GetPivot().Position - b.m:GetPivot().Position).Magnitude < 30 then
				local hit = nil
				for _, pa in a.parts do
					for _, pb in b.parts do
						if (pa.Position - pb.Position).Magnitude < (pa.Size.Magnitude + pb.Size.Magnitude) * 0.5 and obbOverlap(pa, pb) then
							hit = pa.Name .. "/" .. pb.Name
							break
						end
					end
					if hit then break end
				end
				if hit then
					local pa, pb = a.m:GetPivot().Position, b.m:GetPivot().Position
					local rp = root.Position
					table.insert(problems, string.format("%s: %s overlaps %s (%s) pivots %.1f apart; at (%.1f,%.1f) (%.1f,%.1f)", label, a.name, b.name, hit, Vector3.new(pa.X - pb.X, 0, pa.Z - pb.Z).Magnitude, pa.X - rp.X, pa.Z - rp.Z, pb.X - rp.X, pb.Z - rp.Z))
				end
			end
		end
	end
	if worldCheck then
		worldCheck(label)
	end
end

-- the world: visible parts under the folders above, found round each pet part (a pet part's box shrunk to 80%:
-- mesh boxes are loose)
local worldRoots = {}
for _, name in WORLD_FOLDERS do
	local folder = workspace:FindFirstChild(name)
	if folder then
		table.insert(worldRoots, folder)
	end
end
local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Include
overlap.FilterDescendantsInstances = worldRoots
local worldSeen = {}
function worldCheck(label)
	for _, p in pets() do
		local low = math.huge
		for _, part in p.parts do
			low = math.min(low, part.Position.Y - part.Size.Magnitude * 0.5)
		end
		for _, part in p.parts do
			for _, hit in workspace:GetPartBoundsInBox(part.CFrame, part.Size * 0.8, overlap) do
				local top = hit.Position.Y + hit.Size.Y * 0.5
				if hit.Transparency < 1 and hit.LocalTransparencyModifier < 1 and top > low + FLOOR_SLACK
					and obbOverlap(part, hit) then
					local owner = hit:FindFirstAncestorWhichIsA("Model") or hit
					local key = p.name .. "|" .. owner:GetFullName()
					if not worldSeen[key] then
						worldSeen[key] = true
						table.insert(problems, string.format("%s: %s (%s) inside %s (%s)", label, p.name, part.Name, owner:GetFullName(), hit.Name))
					end
				end
			end
		end
	end
end

local results = {}
if MODE == "plaza" then
	-- standing round the plaza (rings at 20, 35, 50 and 62 studs from its middle, 12 spots each), facing the middle with
	-- the camera behind, then facing out: the pets settle, then every check runs (the world check finds the tree, the
	-- boards, the kiosk, the chest, candy canes, presents and pines)
	cam.CameraType = Enum.CameraType.Scriptable
	local ground = root.Position.Y
	for _, ring in { 20, 35, 50, 62 } do
		for step = 0, 11 do
			local a = step * math.pi / 6
			local at = Vector3.new(math.sin(a) * ring, ground, math.cos(a) * ring)
			for _, inward in { true, false } do
				local face = if inward then Vector3.new(0, ground, 0) else at * 2 - Vector3.new(0, ground, 0)
				root.CFrame = CFrame.lookAt(at, Vector3.new(face.X, ground, face.Z))
				local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z).Unit
				local t0 = os.clock()
				while os.clock() - t0 < SETTLE do
					cam.CFrame = CFrame.lookAt(root.Position - look * 12.5 + Vector3.new(0, 5, 0), root.Position + Vector3.new(0, 1.5, 0))
					task.wait()
				end
				sample(string.format("plaza r%d %d° %s", ring, step * 30, if inward then "in" else "out"))
			end
		end
	end
	cam.CameraType = Enum.CameraType.Custom
elseif MODE == "orbit" then
	cam.CameraType = Enum.CameraType.Scriptable
	local function place(yaw, pitch, distance)
		local focus = root.Position + Vector3.new(0, 1.5, 0)
		local dir = CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, 0) * Vector3.new(0, 0, 1)
		cam.CFrame = CFrame.lookAt(focus + dir * distance, focus)
	end
	local base = math.atan2(-root.CFrame.LookVector.X, -root.CFrame.LookVector.Z)
	for _, distance in { 12.5, 0.6, 30 } do
		for step = 0, 15 do
			local yaw = base + step * math.rad(22.5)
			local t0 = os.clock()
			while os.clock() - t0 < SETTLE do
				place(yaw, math.rad(-20), distance)
				task.wait()
			end
			sample(string.format("orbit d%.1f yaw%d", distance, step * 22.5))
		end
	end
	-- a fast full turn: sample every frame-ish
	for step = 0, 60 do
		place(base + step * math.rad(6), math.rad(-20), 12.5)
		task.wait()
		if step % 3 == 0 then sample("fast turn " .. step * 6) end
	end
	-- (pets still gliding to their new spots just after the spin can pass each other; settled, none may overlap)
	for _, wait in { 0.5, 1.5 } do
		local t0 = os.clock()
		while os.clock() - t0 < wait do
			place(base + math.rad(360), math.rad(-20), 12.5)
			task.wait()
		end
		sample(string.format("%.1f s after the fast turn", wait))
	end
	cam.CameraType = Enum.CameraType.Custom
else
	-- walk round the block (camera behind the player, like the default camera)
	cam.CameraType = Enum.CameraType.Scriptable
	local centre = block.Position
	local radius = math.max(block.Size.X, block.Size.Z) / 2 + 6.5
	local fixedLook = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z).Unit
	local conn = game:GetService("RunService").RenderStepped:Connect(function()
		local look = if MODE == "walk_follow" then Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z).Unit else fixedLook
		cam.CFrame = CFrame.lookAt(root.Position - look * 12.5 + Vector3.new(0, 5, 0), root.Position + Vector3.new(0, 1.5, 0))
	end)
	for step = 0, 16 do
		local a = step * math.pi / 8
		local goal = centre + Vector3.new(math.cos(a) * radius, 0, math.sin(a) * radius)
		hum:MoveTo(goal)
		local t0 = os.clock()
		while os.clock() - t0 < 2.2 and (Vector3.new(root.Position.X - goal.X, 0, root.Position.Z - goal.Z)).Magnitude > 2 do
			task.wait(0.25)
			sample("walk " .. step)
		end
		-- face the block and stand (tapping spot from this side)
		root.CFrame = CFrame.lookAt(root.Position, Vector3.new(centre.X, root.Position.Y, centre.Z))
		task.wait(1.2)
		sample("at the block, side " .. step)
	end
	conn:Disconnect()
	cam.CameraType = Enum.CameraType.Custom
end
table.insert(results, string.format("%d samples, %d pet-samples hidden near the camera, %d faded across the view, %d problems", samples, stats.hidden, stats.faded, #problems))
for i = 1, math.min(#problems, 40) do
	table.insert(results, problems[i])
end
return table.concat(results, "\n")
