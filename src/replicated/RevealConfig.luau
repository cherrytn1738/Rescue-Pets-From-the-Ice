--[[
RevealConfig: the rescue reveal's cutscene numbers (docs/GAME_DESIGN.md, "The rescue moment"; client RescueReveal).
When your own block's HP reaches zero, the ice shatters in a short cutscene and the creature is revealed with
"1 in X" (RevealRules) over it. Length and drama grow with rarity. Display only: the server's rescue, rewards and next
block never wait for it.

Each scene (seconds from the block breaking):
  Seconds      the whole cutscene, the reveal included (the creature runs to you after it, RescueMoment)
  Break        when the ice bursts (the cracks spread and the block trembles until then)
  Freeze       a still beat just before the break (a freeze-frame; Legendary and Mythic: a beat of silence)
  Push         how far the camera moves in (share of the way to the block), 0 = no camera move
  Tremble      the block's shake at its strongest (degrees)
  Cracks       glowing crack lines on the shell by the break
  Light        light bursting through the cracks: brightness (0 = none: Common, Uncommon)
  SlowMotion   the burst in slow motion: the pieces' speed at first (1 = normal), easing back to 1
  OneInSize    the "1 in X" text's size in studs over the creature (a BillboardGui), and its rise
]]
local RevealConfig = {}

RevealConfig.Scenes = {
	Common = { Seconds = 2.6, Break = 1.45, Freeze = 0.15, Push = 0.18, Tremble = 3, Cracks = 6, Light = 0, OneInSize = 3.2 },
	Uncommon = { Seconds = 2.8, Break = 1.6, Freeze = 0.15, Push = 0.2, Tremble = 3.5, Cracks = 7, Light = 0, OneInSize = 3.4 },
	Rare = { Seconds = 4, Break = 2.4, Freeze = 0.2, Push = 0.26, Tremble = 4.5, Cracks = 10, Light = 2.5, OneInSize = 3.8 },
	Epic = { Seconds = 5, Break = 3.1, Freeze = 0.25, Push = 0.32, Tremble = 6, Cracks = 13, Light = 4, OneInSize = 4.2 },
	Legendary = { Seconds = 7.5, Break = 4.6, Freeze = 0.6, Push = 0.42, Tremble = 7.5, Cracks = 18, Light = 6, SlowMotion = 0.3, OneInSize = 5 },
	Mythic = { Seconds = 8, Break = 4.9, Freeze = 0.7, Push = 0.46, Tremble = 8, Cracks = 20, Light = 7, SlowMotion = 0.25, OneInSize = 5.4 },
}
-- Reduced effects: this scene for every rarity, without the camera move.
RevealConfig.Reduced = "Common"
-- The "1 in X" text never draws smaller than this on a phone (pixels).
RevealConfig.MinTextPixels = 14
-- After the reveal the label stays this long, then fades.
RevealConfig.LabelSeconds = 2.2

return RevealConfig
