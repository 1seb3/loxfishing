--!strict
-- Fish variants: independent modifiers on top of species rarity and quality.
-- Abyssal is the only launch variant. Odds and value effects are TBD (Phase 4/5,
-- need seb's approval).

export type VariantDef = {
	id: string,
	displayName: string,
}

local byId: { [string]: VariantDef } = {
	Abyssal = table.freeze({ id = "Abyssal", displayName = "Abyssal" }),
}

return table.freeze({ byId = table.freeze(byId) })
