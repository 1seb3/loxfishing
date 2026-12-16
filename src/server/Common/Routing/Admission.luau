--!strict
-- Decides whether a joining player may stay on this server before any save
-- data is loaded for them. Places that restrict arrivals (World, Camp) register
-- a gate; the Menu has none and admits everyone.

local Admission = {}

type Gate = (player: Player) -> boolean

local gate: Gate? = nil

function Admission.setGate(fn: Gate)
	assert(gate == nil, "only one admission gate per place")
	gate = fn
end

-- Yields while the gate checks. A gate that errors denies, so a broken check
-- never lets an unchecked join through to load (and lock) save data.
function Admission.admit(player: Player): boolean
	local current = gate
	if current == nil then
		return true
	end
	local ok, result = pcall(current, player)
	if not ok then
		warn(`[Admission] gate error for {player.UserId}: {result}`)
		return false
	end
	return result == true
end

return Admission
