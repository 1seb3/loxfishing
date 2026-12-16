--!strict
-- DataService: the only module that touches player persistence.
--
-- * Loads each player's profile through ProfileStore (session locked, so a
--   profile is only ever live on one server; teleports between Menu, World and
--   Camp hand the lock over safely).
-- * Runs schema migrations, then fills in any new default fields.
-- * Gameplay systems read with get() and write only through mutate(); writes
--   are replicated to the owning client once per frame per section.
-- * Kicks rather than playing on a default profile if loading fails, so a bad
--   load can never overwrite real data.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Net = require(ReplicatedStorage.Shared.Net)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local TableUtil = require(ReplicatedStorage.Shared.Util.TableUtil)
local Common = ServerScriptService.Server.Common
local ProfileStore = require(Common.Vendor.ProfileStore)
local Template = require(Common.Data.Template)
local Migrations = require(Common.Data.Migrations)
local Admission = require(Common.Routing.Admission)

-- Changing this name starts every player from scratch. Don't.
local STORE_NAME = "PlayerData"
local SNAPSHOT_REQUEST_COOLDOWN = 2

type Data = { [string]: any }

local DataService = {}

-- Fired after a player's profile is loaded, migrated and replicated.
DataService.ProfileLoaded = Signal.new() :: Signal.Signal<Player, Data>
-- Fired just before a profile is released (player leaving or server closing).
DataService.ProfileReleasing = Signal.new() :: Signal.Signal<Player, Data>

local store = ProfileStore.New(STORE_NAME, Template.data)
local profiles: { [Player]: any } = {}
local dirty: { [Player]: { [string]: boolean } } = {}
local lastSnapshotRequest: { [Player]: number } = {}
local loadedEvents: { [Player]: BindableEvent } = {}

local replicatedSet: { [string]: boolean } = {}
for _, section in Template.replicated do
	replicatedSet[section] = true
end

local remoteSnapshot: RemoteEvent
local remoteSection: RemoteEvent

local function snapshot(data: Data): Data
	local out = {}
	for section in replicatedSet do
		out[section] = data[section]
	end
	return out
end

local function flush(player: Player)
	local sections = dirty[player]
	dirty[player] = nil
	local profile = profiles[player]
	if not sections or not profile or player.Parent ~= Players then
		return
	end
	for section in sections do
		remoteSection:FireClient(player, section, profile.Data[section])
	end
end

local function loadProfile(player: Player)
	local profile = store:StartSessionAsync(`Player_{player.UserId}`, {
		Cancel = function()
			return player.Parent ~= Players
		end,
	})

	if profile == nil then
		if player.Parent == Players then
			player:Kick("Your save data couldn't be loaded. Please rejoin in a moment.")
		end
		return
	end

	if Migrations.migrate(profile.Data) == "newer" then
		-- Saved by a newer server version during a rolling update.
		profile:EndSession()
		player:Kick("LoxFishing just updated. Please rejoin to get the new version.")
		return
	end
	TableUtil.reconcile(profile.Data, Template.data)

	profile:AddUserId(player.UserId)

	profile.OnSessionEnd:Connect(function()
		profiles[player] = nil
		if player.Parent == Players then
			player:Kick("Your save data was opened somewhere else. Please rejoin.")
		end
	end)

	if player.Parent ~= Players then
		profile:EndSession()
		return
	end

	profiles[player] = profile
	remoteSnapshot:FireClient(player, snapshot(profile.Data))
	local loaded = loadedEvents[player]
	if loaded then
		loaded:Fire()
	end
	DataService.ProfileLoaded:Fire(player, profile.Data)
end

local function releaseProfile(player: Player)
	local profile = profiles[player]
	profiles[player] = nil
	dirty[player] = nil
	lastSnapshotRequest[player] = nil
	local loaded = loadedEvents[player]
	loadedEvents[player] = nil
	if loaded then
		loaded:Fire() -- release anyone still in waitFor()
		task.defer(loaded.Destroy, loaded)
	end
	if profile then
		DataService.ProfileReleasing:Fire(player, profile.Data)
		profile:EndSession()
	end
end

--[[ Public API ]]

-- Returns the live profile data, or nil if not loaded (yet).
-- Treat the result as read-only; write through mutate().
function DataService.get(player: Player): Data?
	local profile = profiles[player]
	return profile and profile.Data
end

-- Yields until the player's data is loaded, they leave, or timeout passes.
function DataService.waitFor(player: Player, timeout: number?): Data?
	local existing = DataService.get(player)
	if existing then
		return existing
	end
	local loaded = loadedEvents[player]
	if not loaded then
		return nil
	end
	local done = false
	task.delay(timeout or 30, function()
		if not done and loadedEvents[player] == loaded then
			loaded:Fire()
		end
	end)
	loaded.Event:Wait()
	done = true
	return DataService.get(player)
end

-- The only way to change saved data. `fn` receives the section table (or the
-- current value for scalar sections) and may modify it in place or return a
-- replacement. Returns false if the player's data isn't loaded.
function DataService.mutate(player: Player, section: string, fn: (value: any) -> any): boolean
	local profile = profiles[player]
	if not profile then
		return false
	end
	local data = profile.Data
	assert(data[section] ~= nil, `unknown data section {section}`)
	local result = fn(data[section])
	if result ~= nil then
		data[section] = result
	end
	if replicatedSet[section] then
		local sections = dirty[player]
		if not sections then
			sections = {}
			dirty[player] = sections
			task.defer(flush, player)
		end
		sections[section] = true
	end
	return true
end

function DataService.isLoaded(player: Player): boolean
	return profiles[player] ~= nil
end

--[[ Lifecycle ]]

function DataService.init()
	remoteSnapshot = Net.event("DataSnapshot")
	remoteSection = Net.event("DataSection")

	Net.event("DataRequestSnapshot").OnServerEvent:Connect(function(player: Player)
		local now = os.clock()
		if now - (lastSnapshotRequest[player] or -math.huge) < SNAPSHOT_REQUEST_COOLDOWN then
			return
		end
		lastSnapshotRequest[player] = now
		local profile = profiles[player]
		if profile then
			remoteSnapshot:FireClient(player, snapshot(profile.Data))
		end
	end)

	ProfileStore.OnError:Connect(function(message: string, storeName: string, key: string)
		warn(`[DataService] {storeName}/{key}: {message}`)
	end)
end

function DataService.start()
	local function onPlayerAdded(player: Player)
		loadedEvents[player] = Instance.new("BindableEvent")
		-- Joins that didn't come through our own routing are sent away
		-- before their save data is touched.
		if not Admission.admit(player) then
			return
		end
		loadProfile(player)
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	Players.PlayerRemoving:Connect(releaseProfile)
	-- ProfileStore itself flushes every active session on BindToClose.
end

return DataService
