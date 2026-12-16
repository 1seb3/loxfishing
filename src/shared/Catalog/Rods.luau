--!strict
-- Rods are cosmetic only (spec 10.3). Stats live in the upgrade system.

export type RodDef = {
	id: string,
	displayName: string,
	price: number,
	-- Look of the procedural rod model.
	handleColor: Color3,
	blankColor: Color3,
	accentColor: Color3,
}

local list: { RodDef } = {
	{
		id = "willow",
		displayName = "Willow Switch",
		price = 0,
		handleColor = Color3.fromRGB(120, 86, 58),
		blankColor = Color3.fromRGB(176, 150, 104),
		accentColor = Color3.fromRGB(198, 92, 70),
	},
}

local byId: { [string]: RodDef } = {}
for _, r in list do
	byId[r.id] = r
end

return table.freeze({ list = list, byId = byId, DEFAULT = "willow" })
