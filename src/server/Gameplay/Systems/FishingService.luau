--!strict
-- Server authority for fishing. The client only sends intents (equip, cast to
-- a point, reel down/up, yank). This service validates them, decides bites,
-- rolls the fish, runs the minigame simulation and alone grants rewards.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Net)
local Balance = require(Shared.Fishing.Balance)
local Minigame = require(Shared.Fishing.Minigame)
local Roll = require(Shared.Fishing.Roll)
local Species = require(Shared.Catalog.Species)
local Zones = require(Shared.Catalog.Zones)
local Baits = require(Shared.Catalog.Baits)
local Rods = require(Shared.Catalog.Rods)
local RodModel = require(Shared.Fishing.RodModel)
local DataService = require(ServerScriptService.Server.Common.Systems.DataService)
local InventoryService = require(script.Parent.InventoryService)

type Phase = "Ready" | "Waiting" | "Bite" | "Reeling"

type Fish = {
	speciesId: string,
	size: number,
	sizeMult: number,
	quality: string,
	variants: { string },
}

type Session = {
	phase: Phase,
	rod: Model,
	bobber: BasePart?,
	zoneId: string?,
	castOrigin: Vector3?,
	nextBiteAt: number,
	hookDeadline: number,
	fish: Fish?,
	game: Minigame.State?,
	reeling: boolean,
	lastCastAt: number,
}

local FishingService = {}

local sessions: { [Player]: Session } = {}
local rng = Random.new()
local remoteEvent: RemoteEvent

local MAX_DRIFT = 14 -- studs the player may move from where they cast
local CAST_COOLDOWN = 0.6

local function send(player: Player, kind: string, payload: { [string]: any }?)
	remoteEvent:FireClient(player, kind, payload)
end

local function rand(): number
	return rng:NextNumber()
end

local function statLevel(player: Player, id: string): number
	local data = DataService.get(player)
	return data and data.stats[id] or 0
end

local function equippedBait(player: Player): Baits.BaitDef
	local data = DataService.get(player)
	local id = data and data.equipped.bait or ""
	local bait = Baits.byId[id]
	if bait and (bait.infinite or (data and (data.bait[id] or 0) > 0)) then
		return bait
	end
	return Baits.byId[Baits.DEFAULT]
end

local function rootPart(player: Player): BasePart?
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- Finds the fishing zone under `point` by casting down onto the tagged water
-- parts, so any water shape works (boxes, or the island's triangle pieces).
-- Returns the zone id and the water surface height.
local zoneParams = RaycastParams.new()
zoneParams.FilterType = Enum.RaycastFilterType.Include
zoneParams.IgnoreWater = true
local zoneListDirty = true

local function zoneAt(point: Vector3): (string?, number?)
	if zoneListDirty then
		zoneParams.FilterDescendantsInstances = CollectionService:GetTagged(Zones.TAG)
		zoneListDirty = false
	end
	local hit = workspace:Raycast(point + Vector3.new(0, 12, 0), Vector3.new(0, -30, 0), zoneParams)
	if not hit then
		return nil, nil
	end
	local zoneId = hit.Instance:GetAttribute("ZoneId")
	if type(zoneId) ~= "string" or not Zones.byId[zoneId] then
		return nil, nil
	end
	return zoneId, hit.Position.Y
end

CollectionService:GetInstanceAddedSignal(Zones.TAG):Connect(function()
	zoneListDirty = true
end)
CollectionService:GetInstanceRemovedSignal(Zones.TAG):Connect(function()
	zoneListDirty = true
end)

local function clearBobber(session: Session)
	if session.bobber then
		session.bobber:Destroy()
		session.bobber = nil
	end
	RodModel.setLineTarget(session.rod, nil)
end

local function resetToReady(player: Player, session: Session, reason: string?)
	clearBobber(session)
	session.phase = "Ready"
	session.zoneId = nil
	session.castOrigin = nil
	session.fish = nil
	session.game = nil
	session.reeling = false
	if reason then
		send(player, "Reset", { reason = reason })
	end
end

local function unequip(player: Player)
	local session = sessions[player]
	if not session then
		return
	end
	clearBobber(session)
	session.rod:Destroy()
	sessions[player] = nil
	send(player, "Unequipped")
end

local function equip(player: Player)
	if sessions[player] then
		return
	end
	local character = player.Character
	local data = DataService.get(player)
	if not character or not data then
		return
	end
	local rodDef = Rods.byId[data.equipped.rod] or Rods.byId[Rods.DEFAULT]
	local rod = RodModel.build(rodDef)
	if not RodModel.attach(rod, character) then
		rod:Destroy()
		return
	end
	sessions[player] = {
		phase = "Ready",
		rod = rod,
		nextBiteAt = 0,
		hookDeadline = 0,
		reeling = false,
		lastCastAt = 0,
	}
	send(player, "Equipped")
end

local function rollFish(player: Player, zoneId: string): Fish?
	local zone = Zones.byId[zoneId]
	local candidates = {}
	for _, id in zone.species do
		local def = Species.byId[id]
		if def then
			table.insert(candidates, def)
		end
	end
	local picked = Roll.species(candidates, rand)
	if not picked then
		return nil
	end
	local def = Species.byId[picked.id]
	local bait = equippedBait(player)
	local quality = Roll.quality(bait.maxQuality, bait.qualityWeights :: any, rand)
	local sizeMult = Balance.sizeMultiplier(rand(), rand())
	return {
		speciesId = def.id,
		size = math.floor(def.baseSize * sizeMult * 10 + 0.5) / 10,
		sizeMult = sizeMult,
		quality = quality,
		variants = Roll.variants(rand),
	}
end

local function startReeling(player: Player, session: Session)
	local fish = session.fish
	if not fish then
		return
	end
	local def = Species.byId[fish.speciesId]
	local spots = Balance.spotsFor(def.difficulty, fish.quality, fish.sizeMult, fish.variants, rand)
	local reelSpeed = Balance.statValue("reelSpeed", statLevel(player, "reelSpeed"))
	local power = Balance.statValue("rodPower", statLevel(player, "rodPower"))
	session.game = Minigame.new(spots, reelSpeed, power)
	session.phase = "Reeling"
	session.reeling = true
	if session.bobber then
		session.bobber:SetAttribute("Bite", false)
		session.bobber:SetAttribute("Reeling", true)
	end
	-- The client gets the spots and stats (not the species) to run its copy.
	send(player, "Reel", { spots = spots, reelSpeed = reelSpeed, power = power })
end

local function completeCatch(player: Player, session: Session)
	local fish = session.fish :: Fish
	local def = Species.byId[fish.speciesId]
	local bait = equippedBait(player)

	if not bait.infinite then
		DataService.mutate(player, "bait", function(stock)
			stock[bait.id] = math.max(0, (stock[bait.id] or 0) - 1)
			return nil
		end)
	end

	local result = InventoryService.addCatch(player, {
		speciesId = fish.speciesId,
		size = fish.size,
		quality = fish.quality :: any,
		variants = fish.variants,
		zoneId = session.zoneId or "",
	})

	local coins = 0
	if rand() < Balance.statValue("rodLuck", statLevel(player, "rodLuck")) then
		coins = rng:NextInteger(10, 40)
		InventoryService.addMoney(player, coins)
	end

	send(player, "Caught", {
		speciesId = def.id,
		displayName = def.displayName,
		size = fish.size,
		quality = fish.quality,
		variants = fish.variants,
		value = Balance.recordValue(
			def.baseValue,
			def.baseSize,
			fish.size,
			fish.quality,
			fish.variants
		),
		newSpecies = result and result.newSpecies or false,
		newQuality = result and result.newQuality or false,
		newVariant = result and result.newVariant or false,
		stored = result ~= nil and result.record ~= nil,
		coins = coins,
	})
	resetToReady(player, session)
end

--[[ Remote handlers: validate everything. ]]

local function onEquip(player: Player, wantEquip: unknown)
	if type(wantEquip) ~= "boolean" then
		return
	end
	if wantEquip then
		equip(player)
	else
		unequip(player)
	end
end

local function onCast(player: Player, landing: unknown)
	local session = sessions[player]
	if not session or session.phase ~= "Ready" or typeof(landing) ~= "Vector3" then
		return
	end
	local point = landing :: Vector3
	if point.X ~= point.X or point.Y ~= point.Y or point.Z ~= point.Z then
		return -- NaN
	end
	local now = os.clock()
	if now - session.lastCastAt < CAST_COOLDOWN then
		return
	end
	local root = rootPart(player)
	if not root then
		return
	end
	local flat = Vector3.new(point.X - root.Position.X, 0, point.Z - root.Position.Z)
	if flat.Magnitude > Balance.MAX_CAST_DISTANCE + 4 then
		return
	end
	local zoneId, surfaceY = zoneAt(point)
	if not zoneId or not surfaceY then
		send(player, "Reset", { reason = "NoWater" })
		return
	end
	session.lastCastAt = now

	local bobber = RodModel.buildBobber()
	bobber.CFrame = CFrame.new(point.X, surfaceY, point.Z)
	bobber.Parent = workspace
	session.bobber = bobber
	RodModel.setLineTarget(session.rod, bobber)

	session.phase = "Waiting"
	session.zoneId = zoneId
	session.castOrigin = root.Position
	session.nextBiteAt = now + Balance.BITE_CHECK_INTERVAL
	send(player, "Cast", { position = bobber.Position })
end

local function onReel(player: Player, down: unknown)
	local session = sessions[player]
	if not session or type(down) ~= "boolean" then
		return
	end
	if session.phase == "Bite" and down then
		startReeling(player, session)
	elseif session.phase == "Reeling" then
		session.reeling = down :: boolean
	end
end

local function onYank(player: Player)
	local session = sessions[player]
	if session and session.phase == "Reeling" and session.game then
		Minigame.yank(session.game, os.clock())
	end
end

local function onCancel(player: Player)
	local session = sessions[player]
	if session and session.phase ~= "Ready" then
		resetToReady(player, session, "Cancelled")
	end
end

local function tick(dt: number)
	local now = os.clock()
	for player, session in sessions do
		local root = rootPart(player)
		if not root or player.Parent ~= Players then
			continue
		end
		if session.castOrigin and (root.Position - session.castOrigin).Magnitude > MAX_DRIFT then
			resetToReady(player, session, "MovedAway")
			continue
		end

		if session.phase == "Waiting" then
			if now >= session.nextBiteAt then
				session.nextBiteAt = now + Balance.BITE_CHECK_INTERVAL
				local chance = Balance.statValue("catchChance", statLevel(player, "catchChance"))
				if rand() < chance and session.zoneId then
					session.fish = rollFish(player, session.zoneId)
					if session.fish then
						session.phase = "Bite"
						session.hookDeadline = now + Balance.HOOK_WINDOW
						if session.bobber then
							session.bobber:SetAttribute("Bite", true)
						end
						send(player, "Bite")
					end
				end
			end
		elseif session.phase == "Bite" then
			if now > session.hookDeadline then
				session.phase = "Waiting"
				session.fish = nil
				session.nextBiteAt = now + Balance.BITE_CHECK_INTERVAL
				if session.bobber then
					session.bobber:SetAttribute("Bite", false)
				end
				send(player, "Missed")
			end
		elseif session.phase == "Reeling" then
			local state = session.game :: Minigame.State
			Minigame.step(state, dt, session.reeling)
			if state.done then
				completeCatch(player, session)
			elseif state.escaped then
				resetToReady(player, session, "Escaped")
			end
		end
	end
end

function FishingService.init()
	remoteEvent = Net.event("FishingEvent")
	Net.event("FishingEquip").OnServerEvent:Connect(onEquip)
	Net.event("FishingCast").OnServerEvent:Connect(onCast)
	Net.event("FishingReel").OnServerEvent:Connect(onReel)
	Net.event("FishingYank").OnServerEvent:Connect(onYank)
	Net.event("FishingCancel").OnServerEvent:Connect(onCancel)
end

function FishingService.start()
	RunService.Heartbeat:Connect(tick)
	Players.PlayerRemoving:Connect(function(player)
		local session = sessions[player]
		if session then
			clearBobber(session)
			sessions[player] = nil
		end
	end)
	local function watch(player: Player)
		player.CharacterRemoving:Connect(function()
			local session = sessions[player]
			if session then
				clearBobber(session)
				sessions[player] = nil
			end
		end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
end

return FishingService
