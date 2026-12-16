--!strict
-- Short-lived route tickets in MemoryStore. The server that sends a player
-- somewhere issues one; the receiving server consumes it on arrival. A join
-- with no ticket did not come through our own routing (for example a Roblox
-- friend-follow) and is sent to the Menu.

local MemoryStoreService = game:GetService("MemoryStoreService")

local Routing = require(game:GetService("ReplicatedStorage").Shared.Routing)

export type Ticket = Routing.Ticket

local Tickets = {}

local MAP_NAME = "LoxRouteTickets"
local ATTEMPTS = 3

local map: MemoryStoreHashMap? = nil
local function getMap(): MemoryStoreHashMap
	if map == nil then
		map = MemoryStoreService:GetHashMap(MAP_NAME)
	end
	return map :: MemoryStoreHashMap
end

local function retry<T>(fn: () -> T): (boolean, T?)
	local delay = 0.5
	for attempt = 1, ATTEMPTS do
		local ok, result = pcall(fn)
		if ok then
			return true, result
		end
		warn(`[Tickets] attempt {attempt}/{ATTEMPTS}: {result}`)
		if attempt < ATTEMPTS then
			task.wait(delay)
			delay *= 2
		end
	end
	return false, nil
end

local function key(userId: number): string
	return tostring(userId)
end

function Tickets.issue(userId: number, dest: string, owner: number?): boolean
	local ticket: Ticket = { dest = dest, owner = owner, issued = os.time() }
	local ok = retry(function()
		getMap():SetAsync(key(userId), ticket, Routing.TICKET_TTL)
		return true
	end)
	return ok
end

-- Returns (reachable, ticket). reachable is false only if MemoryStore failed,
-- so the caller can fall back instead of bouncing everyone during an outage.
function Tickets.consume(userId: number): (boolean, Ticket?)
	local ok, value = retry(function()
		-- Read then delete. Not atomic, but a ticket only ever belongs to one
		-- user, so the only race is that user joining two servers at once.
		local found = getMap():GetAsync(key(userId)) :: Ticket?
		if found then
			getMap():RemoveAsync(key(userId))
		end
		return found
	end)
	if not ok then
		return false, nil
	end
	local ticket = value :: Ticket?
	if ticket and os.time() - ticket.issued > Routing.TICKET_TTL then
		ticket = nil
	end
	return true, ticket
end

return Tickets
