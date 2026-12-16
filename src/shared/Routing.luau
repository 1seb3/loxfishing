--!strict
-- Where players can be sent, and which arrivals each place accepts. Pure data
-- plus one lookup; the server-side Router and JoinGate enforce it.

local Config = require(script and script.Parent.Config or "./Config")

export type Destination = "Menu" | "World" | "Camp"
export type PlaceKind = "Menu" | "World" | "Camp"

local Routing = {}

-- Destinations a client may ask for while standing in each place.
Routing.REQUESTABLE = table.freeze({
	Menu = table.freeze({ World = true, Camp = true }),
	World = table.freeze({ Menu = true }),
	Camp = table.freeze({ Menu = true }),
}) :: { [string]: { [string]: boolean } }

-- Ticket destinations each place admits. The Menu admits everyone.
Routing.ADMITS = table.freeze({
	World = table.freeze({ World = true }),
	Camp = table.freeze({ Camp = true }),
}) :: { [string]: { [string]: boolean } }

-- Seconds a route ticket stays valid (covers slow teleports).
Routing.TICKET_TTL = 180

-- Reasons shown in the Menu when a player was sent back there.
Routing.REASONS = table.freeze({
	rerouted = "Everyone sets off from here. Pick where you'd like to go.",
	teleportFailed = "That trip didn't work out. Try again in a moment.",
	left = "",
}) :: { [string]: string }

local current: PlaceKind? = nil

-- Each place's entry scripts (server and client) call this first, so shared
-- code knows where it is running without hardcoding place ids.
function Routing.setCurrent(kind: PlaceKind)
	current = kind
end

function Routing.current(): PlaceKind
	assert(current, "Routing.setCurrent was not called by the place entry script")
	return current
end

function Routing.configured(): boolean
	for _, id in Config.PLACE_IDS do
		if id == 0 then
			return false
		end
	end
	return true
end

export type Ticket = {
	dest: string,
	owner: number?, -- Camp: whose camp
	issued: number,
}

-- Spec 13.3a: may this arrival stay on a server of `kind`?
-- reachable: whether the ticket store answered at all.
function Routing.admits(
	kind: string,
	userId: number,
	reachable: boolean,
	ticket: Ticket?,
	sourcePlaceId: number?
): boolean
	if ticket then
		local admits = Routing.ADMITS[kind]
		if not (admits and admits[ticket.dest]) then
			return false
		end
		if ticket.dest == "Camp" and ticket.owner ~= userId then
			return false -- v1 camps are owner-only
		end
		return true
	end
	-- Ticket store down: don't bounce everyone in a loop; accept arrivals
	-- that Roblox reports came from our own Menu place.
	if not reachable then
		return sourcePlaceId ~= nil
			and sourcePlaceId ~= 0
			and sourcePlaceId == Config.PLACE_IDS.Menu
	end
	return false
end

return Routing
