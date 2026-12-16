--!strict
-- Selling fish, stat upgrades, bait licenses and bait, plus the bag actions
-- (keep a fish, equip bait). Every price comes from shared Balance/Catalog
-- data; the client only names what it wants.
--
-- Trading actions require standing near a part tagged "LoxShop".

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Net)
local Balance = require(Shared.Fishing.Balance)
local Species = require(Shared.Catalog.Species)
local Baits = require(Shared.Catalog.Baits)
local DataService = require(ServerScriptService.Server.Common.Systems.DataService)

local ShopService = {}

ShopService.TAG = "LoxShop"
local SHOP_RANGE = 18
local REQUEST_COOLDOWN = 0.15
local MAX_SELL_BATCH = 500

local rResult: RemoteEvent
local lastRequest: { [Player]: number } = {}

local function reply(player: Player, ok: boolean, message: string)
	rResult:FireClient(player, ok, message)
end

local function nearShop(player: Player): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then
		return false
	end
	for _, shop in CollectionService:GetTagged(ShopService.TAG) do
		if shop:IsA("BasePart") and (shop.Position - root.Position).Magnitude <= SHOP_RANGE then
			return true
		end
	end
	return false
end

function ShopService.sellValue(record: { [string]: any }): number
	local def = Species.byId[record.speciesId]
	if not def then
		return 0
	end
	return Balance.recordValue(
		def.baseValue,
		def.baseSize,
		record.size,
		record.quality,
		record.variants
	)
end

-- Removes the fish whose uid is in `uids` (a set) and pays for them.
local function sell(player: Player, uids: { [string]: boolean }): (number, number)
	local total, count = 0, 0
	DataService.mutate(player, "inventory", function(inventory)
		local keep = table.create(#inventory)
		for _, record in inventory do
			if uids[record.uid] then
				total += ShopService.sellValue(record)
				count += 1
			else
				table.insert(keep, record)
			end
		end
		return keep
	end)
	if total > 0 then
		DataService.mutate(player, "money", function(money)
			return money + total
		end)
	end
	return total, count
end

local function spend(player: Player, price: number): boolean
	local data = DataService.get(player)
	if not data or data.money < price then
		return false
	end
	DataService.mutate(player, "money", function(money)
		return money - price
	end)
	return true
end

type Handler = (player: Player, data: { [string]: any }, arg: unknown) -> (boolean, string)

local trade: { [string]: Handler } = {}
local bag: { [string]: Handler } = {}

trade.sell = function(player, data, arg)
	if typeof(arg) ~= "table" then
		return false, "Nothing to sell."
	end
	local set: { [string]: boolean } = {}
	local n = 0
	for _, uid in arg :: { any } do
		if typeof(uid) ~= "string" or #uid > 20 then
			return false, "Nothing to sell."
		end
		n += 1
		if n > MAX_SELL_BATCH then
			return false, "Too many at once."
		end
		set[uid] = true
	end
	local total, count = sell(player, set)
	if count == 0 then
		return false, "Nothing to sell."
	end
	return true, `Sold {count} fish for {total} coins.`
end

trade.sellAll = function(player, data)
	local set: { [string]: boolean } = {}
	for _, record in data.inventory do
		if not record.kept then
			set[record.uid] = true
		end
	end
	local total, count = sell(player, set)
	if count == 0 then
		return false, "Nothing to sell. Kept fish stay in your bag."
	end
	return true, `Sold {count} fish for {total} coins.`
end

trade.buyStat = function(player, data, arg)
	local def = if typeof(arg) == "string" then Balance.STATS[arg] else nil
	if not def then
		return false, "That isn't for sale."
	end
	local id = arg :: string
	local level = data.stats[id] or 0
	if level >= def.maxLevel then
		return false, "Already at the top level."
	end
	local price = def.price(level)
	if not spend(player, price) then
		return false, `You need {price} coins.`
	end
	DataService.mutate(player, "stats", function(stats)
		stats[id] = level + 1
		return nil
	end)
	return true, "Upgraded."
end

trade.buyLicense = function(player, data, arg)
	local bait = if typeof(arg) == "string" then Baits.byId[arg] else nil
	if not bait or bait.licensePrice <= 0 then
		return false, "That isn't for sale."
	end
	if data.baitLicenses[bait.id] then
		return false, "You already have that license."
	end
	if not spend(player, bait.licensePrice) then
		return false, `You need {bait.licensePrice} coins.`
	end
	DataService.mutate(player, "baitLicenses", function(licenses)
		licenses[bait.id] = true
		return nil
	end)
	return true, `You can now buy {bait.displayName}.`
end

trade.buyBait = function(player, data, arg)
	if typeof(arg) ~= "table" then
		return false, "That isn't for sale."
	end
	local req = arg :: { [string]: any }
	local bait = if typeof(req.id) == "string" then Baits.byId[req.id] else nil
	local qty = req.qty
	if
		not bait
		or bait.infinite
		or typeof(qty) ~= "number"
		or qty ~= qty
		or qty < 1
		or qty ~= math.floor(qty)
	then
		return false, "That isn't for sale."
	end
	if not data.baitLicenses[bait.id] then
		return false, "You need the license first."
	end
	local have = data.bait[bait.id] or 0
	qty = math.min(qty, Balance.BAIT_CAP - have)
	if qty <= 0 then
		return false, "Your tackle box is full of that."
	end
	local price = qty * bait.unitPrice
	if not spend(player, price) then
		return false, `You need {price} coins.`
	end
	DataService.mutate(player, "bait", function(stock)
		stock[bait.id] = have + qty
		return nil
	end)
	return true, `Bought {qty} {bait.displayName}.`
end

bag.keep = function(player, data, arg)
	if typeof(arg) ~= "table" then
		return false, ""
	end
	local req = arg :: { [string]: any }
	if typeof(req.uid) ~= "string" or typeof(req.kept) ~= "boolean" then
		return false, ""
	end
	local found = false
	DataService.mutate(player, "inventory", function(inventory)
		for _, record in inventory do
			if record.uid == req.uid then
				record.kept = if req.kept then true else nil
				found = true
				break
			end
		end
		return nil
	end)
	return found, ""
end

bag.equipBait = function(player, data, arg)
	local bait = if typeof(arg) == "string" then Baits.byId[arg] else nil
	if not bait then
		return false, ""
	end
	if bait.licensePrice > 0 and not data.baitLicenses[bait.id] then
		return false, "You don't have that bait yet."
	end
	DataService.mutate(player, "equipped", function(equipped)
		equipped.bait = bait.id
		return nil
	end)
	return true, `Using {bait.displayName}.`
end

function ShopService.init()
	rResult = Net.event("ShopResult")
	Net.event("ShopRequest").OnServerEvent
		:Connect(function(player: Player, action: unknown, arg: unknown)
			if typeof(action) ~= "string" then
				return
			end
			local now = os.clock()
			if now - (lastRequest[player] or -math.huge) < REQUEST_COOLDOWN then
				return
			end
			lastRequest[player] = now
			local data = DataService.get(player)
			if not data then
				return
			end
			local handler = bag[action]
			if not handler then
				handler = trade[action]
				if not handler then
					return
				end
				if not nearShop(player) then
					reply(player, false, "Visit the bait shop to trade.")
					return
				end
			end
			local ok, message = handler(player, data, arg)
			if message ~= "" then
				reply(player, ok, message)
			end
		end)
	Players.PlayerRemoving:Connect(function(player)
		lastRequest[player] = nil
	end)
end

-- Gives every shop counter its prompt, including ones streamed or built later.
function ShopService.start()
	local function addPrompt(part: Instance)
		if not part:IsA("BasePart") or part:FindFirstChild("LoxShopPrompt") then
			return
		end
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "LoxShopPrompt"
		prompt.ActionText = "Trade"
		prompt.ObjectText = "Bait & Tackle"
		prompt.MaxActivationDistance = 12
		prompt.RequiresLineOfSight = false
		prompt.Parent = part
	end
	CollectionService:GetInstanceAddedSignal(ShopService.TAG):Connect(addPrompt)
	for _, part in CollectionService:GetTagged(ShopService.TAG) do
		addPrompt(part)
	end
end

return ShopService
