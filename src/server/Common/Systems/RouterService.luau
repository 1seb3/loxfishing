--!strict
-- Every teleport in the game goes through here. Issues a route ticket for the
-- destination, teleports, and retries or reports failures. Clients may only
-- request the destinations Routing.REQUESTABLE lists for the current place.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local TeleportService = game:GetService("TeleportService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Routing = require(ReplicatedStorage.Shared.Routing)
local Tickets = require(ServerScriptService.Server.Common.Routing.Tickets)
local DataService = require(script.Parent.DataService)

local RouterService = {}

local REQUEST_COOLDOWN = 2
local MAX_RETRIES = 2

local pending: { [Player]: { dest: string, retries: number, options: TeleportOptions, placeId: number } } =
	{}
local lastRequest: { [Player]: number } = {}
local rStatus: RemoteEvent

local function status(player: Player, state: string, message: string?)
	if player.Parent == Players then
		rStatus:FireClient(player, state, message)
	end
end

local function fail(player: Player, message: string)
	pending[player] = nil
	status(player, "Failed", message)
end

local function send(
	player: Player,
	dest: string,
	placeId: number,
	options: TeleportOptions,
	owner: number?
)
	if pending[player] then
		return
	end
	if placeId == 0 then
		fail(player, "This part of the game isn't open yet.")
		return
	end
	pending[player] = { dest = dest, retries = 0, options = options, placeId = placeId }
	status(player, "Leaving", dest)

	if dest ~= "Menu" and not Tickets.issue(player.UserId, dest, owner) then
		fail(player, Routing.REASONS.teleportFailed)
		return
	end

	local ok, err = pcall(function()
		TeleportService:TeleportAsync(placeId, { player }, options)
	end)
	if not ok then
		warn(`[Router] teleport to {dest} failed: {err}`)
		fail(player, Routing.REASONS.teleportFailed)
	end
end

-- Back to the Menu. reason is a key of Routing.REASONS shown on arrival.
function RouterService.toMenu(player: Player, reason: string?)
	local options = Instance.new("TeleportOptions")
	options:SetTeleportData({ reason = reason or "left" })
	send(player, "Menu", Config.PLACE_IDS.Menu, options)
end

-- A public World server picked by Roblox matchmaking.
function RouterService.toWorld(player: Player)
	send(player, "World", Config.PLACE_IDS.World, Instance.new("TeleportOptions"))
end

-- The player's own camp: one reserved server per owner, reused via a saved
-- access code so returning players get their camp back.
function RouterService.toCamp(player: Player)
	local data = DataService.get(player)
	if not data then
		fail(player, "Your save data is still loading.")
		return
	end
	local placeId = Config.PLACE_IDS.Camp
	if placeId == 0 then
		fail(player, "This part of the game isn't open yet.")
		return
	end
	local code = data.hidden.campAccessCode
	if code == "" then
		local ok, result = pcall(function()
			return (TeleportService:ReserveServer(placeId))
		end)
		if not ok then
			warn(`[Router] ReserveServer failed: {result}`)
			fail(player, Routing.REASONS.teleportFailed)
			return
		end
		code = result :: string
		DataService.mutate(player, "hidden", function(hidden)
			hidden.campAccessCode = code
			return nil
		end)
	end
	local options = Instance.new("TeleportOptions")
	options.ReservedServerAccessCode = code
	send(player, "Camp", placeId, options, player.UserId)
end

local HANDLERS: { [string]: (Player) -> () } = {
	Menu = function(p)
		RouterService.toMenu(p, "left")
	end,
	World = RouterService.toWorld,
	Camp = RouterService.toCamp,
}

function RouterService.init()
	rStatus = Net.event("RouteStatus")

	Net.event("RouteRequest").OnServerEvent:Connect(function(player: Player, dest: unknown)
		if typeof(dest) ~= "string" then
			return
		end
		local allowed = Routing.REQUESTABLE[Routing.current()]
		if not (allowed and allowed[dest]) then
			return
		end
		local now = os.clock()
		if now - (lastRequest[player] or -math.huge) < REQUEST_COOLDOWN then
			return
		end
		lastRequest[player] = now
		HANDLERS[dest](player)
	end)

	TeleportService.TeleportInitFailed:Connect(function(player, result, message)
		local entry = pending[player]
		if not entry then
			return
		end
		warn(`[Router] {player.UserId} -> {entry.dest}: {result.Name} {message}`)
		local retryable = result == Enum.TeleportResult.Flooded
			or result == Enum.TeleportResult.Failure
		if retryable and entry.retries < MAX_RETRIES then
			entry.retries += 1
			task.wait(entry.retries * 2)
			if player.Parent ~= Players or pending[player] ~= entry then
				return
			end
			local ok = pcall(function()
				TeleportService:TeleportAsync(entry.placeId, { player }, entry.options)
			end)
			if ok then
				return
			end
		end
		fail(player, Routing.REASONS.teleportFailed)
	end)

	Players.PlayerRemoving:Connect(function(player)
		pending[player] = nil
		lastRequest[player] = nil
	end)
end

return RouterService
