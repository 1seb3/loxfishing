--!strict
-- Picks what bites. Pure: callers pass catalog data and a rand() function,
-- so the server uses Random.new() and tests use a seeded generator.

local Balance = require(script and script.Parent.Balance or "./Balance")

local Roll = {}

export type SpeciesLike = { id: string, rarity: string }

local function weighted<T>(items: { T }, weightOf: (T) -> number, rand: () -> number): T?
	local total = 0
	for _, item in items do
		total += weightOf(item)
	end
	if total <= 0 then
		return nil
	end
	local pick = rand() * total
	for _, item in items do
		pick -= weightOf(item)
		if pick < 0 then
			return item
		end
	end
	return items[#items]
end

function Roll.species(candidates: { SpeciesLike }, rand: () -> number): SpeciesLike?
	return weighted(candidates, function(s)
		return Balance.RARITY_WEIGHTS[s.rarity] or 0
	end, rand)
end

-- Quality from bait weights, never above the bait's cap.
function Roll.quality(maxQuality: string, weights: { [string]: number }, rand: () -> number): string
	local cap = Balance.QUALITY_ORDER[maxQuality] or 1
	local allowed = {}
	for i = 1, cap do
		local q = Balance.QUALITIES[i]
		if (weights[q] or 0) > 0 then
			table.insert(allowed, q)
		end
	end
	return weighted(allowed, function(q)
		return weights[q]
	end, rand) or "Normal"
end

function Roll.variants(rand: () -> number): { string }
	local out = {}
	-- Stable order so results are reproducible.
	local ids = {}
	for id in Balance.VARIANTS do
		table.insert(ids, id)
	end
	table.sort(ids)
	for _, id in ids do
		if rand() < Balance.VARIANTS[id].chance then
			table.insert(out, id)
		end
	end
	return out
end

return Roll
