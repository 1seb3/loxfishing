--!strict
-- Owns the fish inventory and the journal. Journal entries are written on
-- every catch and never removed, so selling a fish keeps its discovery
-- (spec 8.6, 10.4).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Types = require(ReplicatedStorage.Shared.Types)
local DataService = require(ServerScriptService.Server.Common.Systems.DataService)

local InventoryService = {}

-- Hidden safety cap that protects the 4 MB save limit. Far above normal play;
-- not a gameplay storage limit (spec 10.1).
local SAFETY_CAP = 3000

export type CatchInput = {
	speciesId: string,
	size: number,
	quality: Types.QualityId,
	variants: { string },
	zoneId: string,
}

export type CatchResult = {
	record: Types.FishRecord?, -- nil if the safety cap was hit
	newSpecies: boolean,
	newQuality: boolean,
	newVariant: boolean,
}

function InventoryService.addCatch(player: Player, input: CatchInput): CatchResult?
	local data = DataService.get(player)
	if not data then
		return nil
	end

	local result: CatchResult =
		{ record = nil, newSpecies = false, newQuality = false, newVariant = false }

	DataService.mutate(player, "journal", function(journal)
		local entry = journal[input.speciesId]
		if not entry then
			entry = { qualities = {}, variants = {}, largest = 0, smallest = 0, timesCaught = 0 }
			journal[input.speciesId] = entry
			result.newSpecies = true
		end
		if not entry.qualities[input.quality] then
			entry.qualities[input.quality] = true
			result.newQuality = true
		end
		for _, v in input.variants do
			if not entry.variants[v] then
				entry.variants[v] = true
				result.newVariant = true
			end
		end
		entry.largest = math.max(entry.largest, input.size)
		entry.smallest = if entry.smallest == 0
			then input.size
			else math.min(entry.smallest, input.size)
		entry.timesCaught += 1
		return nil
	end)

	if #data.inventory >= SAFETY_CAP then
		return result
	end

	local id = data.nextFishId
	data.nextFishId = id + 1 -- server-only field, no replication needed
	local record: Types.FishRecord = {
		uid = tostring(id),
		speciesId = input.speciesId,
		size = input.size,
		quality = input.quality,
		variants = table.clone(input.variants),
		zoneId = input.zoneId,
		caughtAt = os.time(),
	}
	DataService.mutate(player, "inventory", function(inventory)
		table.insert(inventory, record)
		return nil
	end)
	result.record = record
	return result
end

function InventoryService.addMoney(player: Player, amount: number)
	assert(
		amount >= 0 and amount == math.floor(amount),
		"money must be a whole, non-negative amount"
	)
	DataService.mutate(player, "money", function(money)
		return money + amount
	end)
end

return InventoryService
