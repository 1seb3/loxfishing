--!strict
-- LoxFishing's own species roster. Starter pond set for the fishing slice;
-- the full roster comes with the world build (Phase 4).
--
-- rarity: species rarity bucket (see Fishing/Balance RARITY_WEIGHTS).
-- difficulty: 1 (easy) to 5 (hard); drives yank spots and resistance.
-- baseSize in centimetres; baseValue in coins at Normal quality, base size.

local Types = require(script.Parent.Parent.Types)

local list: { Types.SpeciesDef } = {
	{
		id = "pebble_minnow",
		displayName = "Pebble Minnow",
		water = "Fresh",
		rarity = "Common",
		baseSize = 7,
		baseValue = 6,
		difficulty = 1,
	},
	{
		id = "mossback_perch",
		displayName = "Mossback Perch",
		water = "Fresh",
		rarity = "Common",
		baseSize = 24,
		baseValue = 10,
		difficulty = 1,
	},
	{
		id = "puddle_bream",
		displayName = "Puddle Bream",
		water = "Fresh",
		rarity = "Common",
		baseSize = 20,
		baseValue = 9,
		difficulty = 1,
	},
	{
		id = "copper_carp",
		displayName = "Copper Carp",
		water = "Fresh",
		rarity = "Uncommon",
		baseSize = 55,
		baseValue = 22,
		difficulty = 2,
	},
	{
		id = "reedtail_pike",
		displayName = "Reedtail Pike",
		water = "Fresh",
		rarity = "Uncommon",
		baseSize = 70,
		baseValue = 28,
		difficulty = 3,
	},
	{
		id = "whisker_cat",
		displayName = "Whiskercat",
		water = "Fresh",
		rarity = "Rare",
		baseSize = 90,
		baseValue = 45,
		difficulty = 3,
	},
	{
		id = "lantern_gudgeon",
		displayName = "Lantern Gudgeon",
		water = "Fresh",
		rarity = "Rare",
		baseSize = 15,
		baseValue = 60,
		difficulty = 2,
	},
	{
		id = "old_kettle",
		displayName = "Old Kettlefish",
		water = "Fresh",
		rarity = "Legendary",
		baseSize = 140,
		baseValue = 180,
		difficulty = 5,
	},
}

local byId: { [string]: Types.SpeciesDef } = {}
for _, s in list do
	byId[s.id] = s
end

return table.freeze({ list = list, byId = byId })
