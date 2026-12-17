--[[
LayerConfig: the glacier's ice layers and the ice block (docs/GAME_DESIGN.md, "Glacier depth" and
"The ice block"). Every number here is a starting value for the economy simulation.

 * Layers[n]: Number, Id, Name, MinLevel/MaxLevel (the block levels it covers), Look (the doc's
   description), IceLookId (the ice look's asset or material, nil until it is made), Odds (percent
   chance of each rarity when a block in this layer rolls its creature; they add up to 100), and
   RequiresRebirths (a layer that only opens with rebirths).
 * Layer 5 is the floor until rebirths open deeper layers: blocks past its MaxLevel stay in the
   deepest layer the player has opened, with HP still rising (LayerForLevel).
 * Each creature of a rarity is at least 3 times rarer than each creature of the rarity below, on every layer, for a
   player without luck: a rarity's percent is split evenly among its creatures in the layer (CreatureConfig.PoolForLayer),
   so the rarer tiers, with fewer creatures, get much smaller percents (tests/LayerConfig.spec.luau checks it).
 * The server always rolls from the current layer's table; Lucky Ice and the Mythic Block product
   change the odds on top of it.
 * Pity: Rarity, After and FirstRunAfter. Only rescues on a layer whose pool has that rarity count (from Ancient Ice,
   level 21, down): each one without a creature of that rarity or rarer counts one (the save's Pity), and any of that
   rarity or rarer resets it. Once the limit less one have been counted, the next block from the ice there is that
   rarity or rarer (BlockRules.PityDue, IceBlockService), so one always comes within the limit's counted rescues. The
   limit is FirstRunAfter until the book has a creature of that rarity or rarer (the guaranteed first Epic, in
   whichever run first reaches level 21), then After.
 * The tests in tests/LayerConfig.spec.luau check these tables against the design doc.
]]
local LayerConfig = {}

LayerConfig.LevelsPerLayer = 10
LayerConfig.FloorLayer = 5 -- the deepest layer reachable without rebirths

-- The pity (docs/GAME_DESIGN.md, "Glacier depth"): an Epic or better within 50 rescues from Ancient Ice (only blocks
-- from level 21 count), and the first one within FirstRunAfter of them.
LayerConfig.Pity = { Rarity = "Epic", After = 50, FirstRunAfter = 6 }

LayerConfig.Layers = {
	{ Number = 1, Id = "FreshSnow", Name = "Fresh Snow", MinLevel = 1, MaxLevel = 10, Look = "Packed white snow, soft edges", IceLookId = nil,
		Odds = { Common = 75, Uncommon = 25 } },
	{ Number = 2, Id = "BlueIce", Name = "Blue Ice", MinLevel = 11, MaxLevel = 20, Look = "Clear pale blue", IceLookId = nil,
		Odds = { Common = 75.2, Uncommon = 20, Rare = 4.8 } },
	{ Number = 3, Id = "AncientIce", Name = "Ancient Ice", MinLevel = 21, MaxLevel = 30, Look = "Deep blue with trapped bubbles", IceLookId = nil,
		Odds = { Common = 71.25, Uncommon = 20, Rare = 8, Epic = 0.75 } },
	{ Number = 4, Id = "CrystalIce", Name = "Crystal Ice", MinLevel = 31, MaxLevel = 40, Look = "Faceted, sparkling", IceLookId = nil,
		Odds = { Common = 70.73, Uncommon = 20, Rare = 8, Epic = 1.25, Legendary = 0.02 } },
	{ Number = 5, Id = "PrimordialIce", Name = "Primordial Ice", MinLevel = 41, MaxLevel = 50, Look = "Dark teal with glowing veins", IceLookId = nil,
		Odds = { Common = 69.946, Uncommon = 20, Rare = 8, Epic = 2, Legendary = 0.05, Mythic = 0.004 } },
	-- Opened at rebirth 3 (RebirthConfig).
	{ Number = 6, Id = "FrozenCore", Name = "Frozen Core", MinLevel = 51, MaxLevel = 60, Look = "Black ice lit from inside", IceLookId = nil,
		RequiresRebirths = 3,
		Odds = { Common = 69.392, Uncommon = 20, Rare = 8, Epic = 2.5, Legendary = 0.1, Mythic = 0.008 } },
}

-- The ice block. BlockHP(L) = BaseHp × HpGrowth^(L - 1) up to level SlowerFromLevel, then each level after it
-- multiplies by SlowerHpGrowth instead (a player's damage grows ever slower late on: Frost Cores multiply crystals,
-- not damage, so the deep levels would otherwise stop at about level 50).
LayerConfig.Block = {
	BaseHp = 100,
	HpGrowth = 1.5,
	SlowerFromLevel = 40,
	SlowerHpGrowth = 1.22,
	CrackStages = { 20, 40, 60, 80, 100 }, -- percent damage at each crack stage (100 = it shatters)
	HeightAtFirstLevel = 14, -- studs, at level 1 (about 2.5 avatars)
	HeightAtLevel50 = 20, -- studs, by level 50 (and after)
	-- The next block's sled ride after a rescue, in seconds (Fast Sled takes 1 s off per tier). The doc
	-- sets no base time; 4 s is our starting value.
	ArriveSeconds = 4,
	-- A block the player's own hit must break (the final blow) waits on this much HP (IceBlockService); the client never
	-- shows its predicted HP below it (SwingRules.ShownHp).
	HeldHp = 1,
}

function LayerConfig.BlockHp(level: number): number
	local block = LayerConfig.Block
	local early = math.min(level, block.SlowerFromLevel)
	local late = math.max(0, level - block.SlowerFromLevel)
	return block.BaseHp * block.HpGrowth ^ (early - 1) * block.SlowerHpGrowth ^ late
end

-- The layer a block of this level is made of, for a player who has opened layers up to
-- maxLayerOpened: the layer whose level range holds it, or the deepest opened layer once the level is
-- past every opened layer's range.
function LayerConfig.LayerForLevel(level: number, maxLayerOpened: number)
	local deepest = LayerConfig.Layers[1]
	for _, layer in LayerConfig.Layers do
		if layer.Number <= maxLayerOpened then
			if level >= layer.MinLevel and level <= layer.MaxLevel then
				return layer
			end
			if layer.Number > deepest.Number then
				deepest = layer
			end
		end
	end
	return deepest
end

function LayerConfig.Get(number: number)
	return LayerConfig.Layers[number]
end

return LayerConfig
