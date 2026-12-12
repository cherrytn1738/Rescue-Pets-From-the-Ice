--[[
JuiceRules (pure, shared): the rules behind the effects while you tap (client Juice; settings SwingConfig.Juice;
docs/GAME_DESIGN.md "Juice"; spec tests/Juice.spec.luau). Everything grows with the Rhythm Streak's heat:
 * JuiceRules.Heat(step, steps) -> 0..1          0 before the streak and at its first note, 1 at the top note
 * JuiceRules.Colour(heat, juice) -> Color3       Cold (the first note's blue) to Warm (the top note's gold)
 * JuiceRules.Scale(base, heat, juice) -> number  base x (1 + Grow x heat): bigger at the top
 * JuiceRules.Count(base, heat, juice, reduced?, reducedCount?) -> integer   how many of something: grows like Scale,
                                                  rounded; with reduced effects reducedCount (default 0)
]]
local JuiceRules = {}

function JuiceRules.Heat(step: number?, steps: number): number
	if type(step) ~= "number" or step < 1 or steps <= 1 then
		return 0
	end
	return math.clamp((step - 1) / (steps - 1), 0, 1)
end

function JuiceRules.Colour(heat: number, juice): Color3
	return juice.Cold:Lerp(juice.Warm, math.clamp(heat, 0, 1))
end

function JuiceRules.Scale(base: number, heat: number, juice): number
	return base * (1 + juice.Grow * math.clamp(heat, 0, 1))
end

function JuiceRules.Count(base: number, heat: number, juice, reduced: boolean?, reducedCount: number?): number
	if reduced then
		return reducedCount or 0
	end
	return math.max(0, math.floor(JuiceRules.Scale(base, heat, juice) + 0.5))
end

return JuiceRules
