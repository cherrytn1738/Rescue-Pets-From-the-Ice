-- IceComet spec: the Ice Comet's rules (IceCometRules, GameConfig.IceComet; docs/GAME_DESIGN.md, "Social and events"):
-- one tap per player per comet, only within reach and while it stands, a short cooldown on requests, and GO!'s spot
-- beside the comet on the plaza's side, within tapping range, and the way back to the block after the tap.
return function(sources)
	local passed = 0
	local function check(condition, message)
		assert(condition, message)
		passed += 1
	end

	local GameConfig = assert(loadstring(sources.GameConfig, "GameConfig"))()
	local Rules = assert(loadstring(sources.IceCometRules, "IceCometRules"))()
	local settings = GameConfig.IceComet

	local function request(changes)
		local r = { now = 100, lastTapAt = nil, landed = true, endsAt = 130, cometId = 3, tappedId = 2, alive = true, offset = Vector3.new(8, 2, 5) }
		for key, value in changes or {} do
			r[key] = value
		end
		return r
	end
	check(Rules.CanTap(request(), settings), "a live player next to a standing comet gets Comet Power")
	local ok, reason = Rules.CanTap(request({ tappedId = 3 }), settings)
	check(not ok and reason == "already tapped", "once per player per comet")
	check(Rules.CanTap(request({ cometId = 4, tappedId = 3 }), settings), "...and again on the next comet")
	ok, reason = Rules.CanTap(request({ landed = false }), settings)
	check(not ok and reason == "no comet", "nothing while no comet stands")
	ok, reason = Rules.CanTap(request({ now = 130 }), settings)
	check(not ok and reason == "no comet", "nothing once its time is up")
	ok, reason = Rules.CanTap(request({ alive = false }), settings)
	check(not ok and reason == "no character", "not without a live character")
	ok, reason = Rules.CanTap(request({ offset = false }), settings) -- (false: a table can't hold nil)
	check(not ok and reason == "no character", "not without a position")
	local reach = settings.Radius + settings.RangeSlack
	check(Rules.CanTap(request({ offset = Vector3.new(reach - 0.1, 0, 0) }), settings), "within reach (Radius plus the slack for a moving player)")
	ok, reason = Rules.CanTap(request({ offset = Vector3.new(reach * 0.8, 0, reach * 0.8) }), settings)
	check(not ok and reason == "too far", "too far, measured flat")
	ok, reason = Rules.CanTap(request({ offset = Vector3.new(0, 40, 0) }), settings)
	check(not ok and reason == "too far", "not from high above")
	ok, reason = Rules.CanTap(request({ lastTapAt = 100 - Rules.TapCooldown / 2 }), settings)
	check(not ok and reason == "too soon", "requests are limited to one every TapCooldown")
	check(Rules.CanTap(request({ lastTapAt = 100 - Rules.TapCooldown }), settings), "...then fine again")
	check(Rules.TapCooldown > 0 and Rules.TapCooldown <= 0.5, "a short cooldown")

	-- GO!: beside the comet, on the plaza's side, facing it
	local spot = Vector3.new(0, 0, -34)
	for _, side in { -0.6, 0, 0.6, 5 } do
		local arrival = Rules.Arrival(spot, side, settings)
		local flat = Vector3.new(arrival.Position.X - spot.X, 0, arrival.Position.Z - spot.Z)
		check(math.abs(flat.Magnitude - settings.ArriveDistance) < 1e-6, "GO! lands ArriveDistance from the comet")
		check(flat.Unit:Dot(Vector3.new(0, 0, 1)) > math.cos(0.61), "...on the plaza's side of it")
		check(arrival.LookVector:Dot(-flat.Unit) > 0.99, "...facing it")
		check(math.abs(arrival.Position.Y - 3) < 1e-6, "...a little above the ground")
	end
	-- GO! lands within tapping range (the pre-launch run's five comets were all out of reach): every side, with a margin
	-- for the character's lag and its size, and clear of the comet's collider (a 7.5-stud ball) and mesh (~9.5 across)
	for side = -0.6, 0.6, 0.05 do
		local arrival = Rules.Arrival(spot, side, settings)
		local flat = Vector3.new(arrival.Position.X - spot.X, 0, arrival.Position.Z - spot.Z).Magnitude
		check(flat <= settings.Radius - 2, `GO! (side {side}) lands {flat} studs out: inside the client's tap Radius with 2 to spare`)
		check(flat >= 9.5 / 2 + 2, "...clear of the comet itself")
	end
	check(settings.ArriveDistance <= settings.Radius - 2, "ArriveDistance is inside Radius")
	-- the way back: after the tap's Comet Power, a GO! trip returns to the block
	check(type(settings.ReturnSeconds) == "number" and settings.ReturnSeconds > 0.5 and settings.ReturnSeconds <= 3, "back to the block soon after the tap")
	check(type(settings.ReturnNear) == "number" and settings.ReturnNear > settings.Radius + settings.RangeSlack, "...or when the comet goes, if still beside it")

	return passed
end
