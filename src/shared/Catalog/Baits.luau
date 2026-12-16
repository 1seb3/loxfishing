--!strict
-- Bait sets the highest quality a cast can roll, and the odds within that cap.
-- LoxFishing's own bait set and numbers (tunable; see docs/BALANCE.md).

local Types = require(script.Parent.Parent.Types)

export type BaitDef = {
	id: string,
	displayName: string,
	infinite: boolean, -- never consumed
	licensePrice: number, -- 0 = owned from the start
	unitPrice: number, -- coins per bait once licensed (0 for infinite)
	maxQuality: Types.QualityId,
	-- Relative weights per quality; tiers above maxQuality are ignored.
	qualityWeights: { [Types.QualityId]: number },
}

local list: { BaitDef } = {
	{
		id = "breadball",
		displayName = "Bread Ball",
		infinite = true,
		licensePrice = 0,
		unitPrice = 0,
		maxQuality = "Normal",
		qualityWeights = { Normal = 1 },
	},
	{
		id = "mealworm",
		displayName = "Mealworm",
		infinite = false,
		licensePrice = 150,
		unitPrice = 2,
		maxQuality = "Silver",
		qualityWeights = { Normal = 70, Bronze = 22, Silver = 8 },
	},
	{
		id = "glowgrub",
		displayName = "Glow Grub",
		infinite = false,
		licensePrice = 1200,
		unitPrice = 6,
		maxQuality = "Gold",
		qualityWeights = { Normal = 55, Bronze = 25, Silver = 14, Gold = 6 },
	},
	{
		id = "shrimpball",
		displayName = "Shrimp Ball",
		infinite = false,
		licensePrice = 6000,
		unitPrice = 14,
		maxQuality = "Diamond",
		qualityWeights = { Normal = 45, Bronze = 25, Silver = 17, Gold = 9, Diamond = 4 },
	},
	{
		id = "fossilfly",
		displayName = "Fossil Fly",
		infinite = false,
		licensePrice = 20000,
		unitPrice = 35,
		maxQuality = "Primordial",
		qualityWeights = {
			Normal = 38,
			Bronze = 25,
			Silver = 18,
			Gold = 11,
			Diamond = 6,
			Primordial = 2,
		},
	},
}

local byId: { [string]: BaitDef } = {}
for _, b in list do
	byId[b.id] = b
end

return table.freeze({
	list = list,
	byId = byId,
	DEFAULT = "breadball",
})
