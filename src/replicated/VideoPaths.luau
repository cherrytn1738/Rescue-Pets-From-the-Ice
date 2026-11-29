--[[
VideoPaths: the smooth camera moves of the debug menu's Video section (Studio only; VideoTools.client plays them),
as plain maths so they can be checked (tests/Video.spec.luau). Each move is a function of t (0 at the start, 1 at the
end) giving the camera's position and the point it looks at; every move eases in and out, so it starts and stops
gently, and the camera then holds the last frame until Stop (VideoTools.client).

  VideoPaths.Moves                        the move ids, in menu order (and the default seconds each)
  VideoPaths.Ease(t) -> number            smooth start and stop (0 -> 0, 1 -> 1, no jump in speed)
  VideoPaths.At(move, t, places) -> (position, lookAt)
      places: { Block = the ice block's centre, Front = which way the plot's open front faces (a flat unit vector, from
      the block towards the plaza), Plaza = the plaza's centre, Ground = the ground's height, StartYaw = the camera's
      yaw when the orbit starts (radians) }
]]
local VideoPaths = {}

VideoPaths.Moves = {
	{ Id = "OrbitPlot", Label = "Slow orbit round your plot", Seconds = 24 },
	{ Id = "PushIn", Label = "Push in on your ice block", Seconds = 8 },
	{ Id = "PlazaFlyOver", Label = "Fly over the plaza", Seconds = 14 },
}

local byId = {}
for _, move in VideoPaths.Moves do
	byId[move.Id] = move
end

function VideoPaths.Get(id: string)
	return byId[id]
end

-- Smoothstep's smoother cousin: no jump in speed or acceleration at either end.
function VideoPaths.Ease(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * t * (t * (t * 6 - 15) + 10)
end

local function flat(v: Vector3): Vector3
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 1e-4 then f.Unit else Vector3.zAxis
end

function VideoPaths.At(move: string, t: number, places): (Vector3, Vector3)
	local e = VideoPaths.Ease(t)
	local block, ground = places.Block, places.Ground
	if move == "OrbitPlot" then
		-- once round the block, 52 studs out and 24 up, looking at its upper middle
		local yaw = (places.StartYaw or 0) + e * math.pi * 2
		local around = Vector3.new(math.sin(yaw), 0, math.cos(yaw)) * 52
		return Vector3.new(block.X, ground + 24, block.Z) + around, block + Vector3.new(0, 4, 0)
	elseif move == "PushIn" then
		-- from out over the plot's front, high, gliding in low towards the ice
		local front = flat(places.Front)
		local side = front:Cross(Vector3.yAxis)
		local from = block + front * 48 + side * 6 + Vector3.new(0, 16, 0)
		local to = block + front * 17 + side * 2 + Vector3.new(0, 5, 0)
		local position = from:Lerp(to, e)
		local look = (block + Vector3.new(0, 6, 0)):Lerp(block + Vector3.new(0, 3, 0), e)
		return Vector3.new(position.X, math.max(position.Y, ground + 4), position.Z), look
	elseif move == "PlazaFlyOver" then
		-- across the plaza, slow and fairly low, looking ahead along the way (about 25 degrees down)
		local plaza = places.Plaza
		local from = plaza + Vector3.new(-110, 48, 100)
		local to = plaza + Vector3.new(90, 30, -80)
		local position = from:Lerp(to, e)
		local ahead = flat(to - from)
		local look = Vector3.new(position.X, places.Ground + 12, position.Z) + ahead * 75
		return position, look
	end
	return block + Vector3.new(0, 20, 30), block
end

return VideoPaths
