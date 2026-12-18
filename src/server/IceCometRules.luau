--[[
IceCometRules: the Ice Comet's decisions as pure functions (docs/GAME_DESIGN.md, "Social and events";
GameConfig.IceComet), so tests/IceComet.spec.luau can check them; IceCometService gathers the facts and acts.

  CanTap(request, settings) -> ok, reason   whether a CometTap gives Comet Power. Refused: asked again within
      TapCooldown seconds ("too soon"), no comet standing or it's going ("no comet"), this player already tapped this
      comet ("already tapped"), no live character ("no character"), or too far: more than Radius + RangeSlack studs
      away horizontally, or 30 studs up or down ("too far").
  Arrival(spot, side, settings) -> CFrame   where GO! puts a player: ArriveDistance studs (inside Radius) from the comet on the plaza's
      side of it (towards the plaza's centre), turned by `side` radians (-0.6..0.6: a crowd doesn't land in one spot),
      3 studs up, facing the comet.
]]
local IceCometRules = {}

IceCometRules.TapCooldown = 0.2 -- seconds between a player's CometTap requests (more are ignored)

export type TapRequest = {
	now: number, -- os.clock()
	lastTapAt: number?, -- this player's last request (os.clock), if any
	landed: boolean,
	endsAt: number, -- os.clock() time the standing comet goes
	cometId: number,
	tappedId: number?, -- the comet this player last tapped
	alive: boolean,
	offset: Vector3?, -- the character's position minus the comet's spot
}

function IceCometRules.CanTap(request: TapRequest, settings): (boolean, string?)
	if request.lastTapAt and request.now - request.lastTapAt < IceCometRules.TapCooldown then
		return false, "too soon"
	end
	if not request.landed or request.now >= request.endsAt then
		return false, "no comet"
	end
	if request.tappedId == request.cometId then
		return false, "already tapped"
	end
	if not request.alive or typeof(request.offset) ~= "Vector3" then
		return false, "no character"
	end
	local offset = request.offset :: Vector3
	local flat = Vector3.new(offset.X, 0, offset.Z).Magnitude
	if flat > settings.Radius + settings.RangeSlack or math.abs(offset.Y) >= 30 then
		return false, "too far"
	end
	return true, nil
end

function IceCometRules.Arrival(spot: Vector3, side: number, settings): CFrame
	local towardCentre = Vector3.new(-spot.X, 0, -spot.Z)
	if towardCentre.Magnitude < 1e-3 then
		towardCentre = Vector3.new(0, 0, 1)
	end
	local angle = math.atan2(towardCentre.Z, towardCentre.X) + math.clamp(side, -0.6, 0.6)
	local at = spot + Vector3.new(math.cos(angle), 0, math.sin(angle)) * settings.ArriveDistance + Vector3.new(0, 3, 0)
	return CFrame.lookAt(at, Vector3.new(spot.X, at.Y, spot.Z))
end

return IceCometRules
