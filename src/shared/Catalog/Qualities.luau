--!strict
-- Quality tiers. Value multipliers and catch difficulty are balanced in Phase 5
-- and need seb's approval, so they are intentionally absent here.

local Types = require(script.Parent.Parent.Types)

export type QualityDef = {
	id: Types.QualityId,
	order: number,
}

local list: { QualityDef } = {
	{ id = "Normal", order = 1 },
	{ id = "Bronze", order = 2 },
	{ id = "Silver", order = 3 },
	{ id = "Gold", order = 4 },
	{ id = "Diamond", order = 5 },
	{ id = "Primordial", order = 6 },
}

local byId: { [string]: QualityDef } = {}
for _, q in list do
	byId[q.id] = table.freeze(q)
end

return table.freeze({
	list = table.freeze(list),
	byId = table.freeze(byId),
})
