--!strict
-- Spec 13.3a: every World and Camp arrival must come through the Menu. A join
-- without a valid route ticket (a Roblox friend-follow, a stale link, a
-- client-started teleport) is sent to the Menu before any save data loads.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Routing = require(ReplicatedStorage.Shared.Routing)
local Common = ServerScriptService.Server.Common
local Admission = require(Common.Routing.Admission)
local Tickets = require(Common.Routing.Tickets)
local RouterService = require(Common.Systems.RouterService)

local JoinGate = {}

local function gate(player: Player): boolean
	if RunService:IsStudio() or not Routing.configured() then
		-- Studio playtests and unconfigured builds start here directly.
		return true
	end
	local reachable, ticket = Tickets.consume(player.UserId)
	local joinData = player:GetJoinData()
	local admitted =
		Routing.admits(Routing.current(), player.UserId, reachable, ticket, joinData.SourcePlaceId)
	if not admitted and player.Parent == Players then
		RouterService.toMenu(player, "rerouted")
		-- If the teleport itself fails, don't leave them in limbo here.
		task.delay(30, function()
			if player.Parent == Players then
				player:Kick("Please join LoxFishing from its main page.")
			end
		end)
	end
	return admitted
end

function JoinGate.init()
	Admission.setGate(gate)
end

return JoinGate
