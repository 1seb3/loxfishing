--!strict
-- Client mirror of the local player's replicated save data. Read-only: every
-- change happens on the server and arrives here.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)

local DataController = {}

-- Fired as (section, newValue) whenever a section changes.
DataController.Changed = Signal.new() :: Signal.Signal<string, any>
-- Fired once when the first snapshot arrives.
DataController.Loaded = Signal.new() :: Signal.Signal<()>

local mirror: { [string]: any }? = nil

function DataController.isLoaded(): boolean
	return mirror ~= nil
end

function DataController.get(section: string): any
	return mirror and mirror[section]
end

function DataController.waitUntilLoaded()
	if mirror == nil then
		DataController.Loaded:Wait()
	end
end

-- Calls fn(value) now (once loaded) and on every later change to `section`.
function DataController.observe(section: string, fn: (value: any) -> ())
	local connection = DataController.Changed:Connect(function(changed, value)
		if changed == section then
			fn(value)
		end
	end)
	task.spawn(function()
		DataController.waitUntilLoaded()
		fn(DataController.get(section))
	end)
	return connection
end

function DataController.init()
	Net.event("DataSnapshot").OnClientEvent:Connect(function(data: { [string]: any })
		local first = mirror == nil
		mirror = data
		if first then
			DataController.Loaded:Fire()
		end
		for section, value in data do
			DataController.Changed:Fire(section, value)
		end
	end)

	Net.event("DataSection").OnClientEvent:Connect(function(section: string, value: any)
		if mirror == nil then
			return -- snapshot will carry it
		end
		mirror[section] = value
		DataController.Changed:Fire(section, value)
	end)
end

function DataController.start()
	-- Covers the case where the server sent the snapshot before we listened.
	if mirror == nil then
		Net.event("DataRequestSnapshot"):FireServer()
	end
end

return DataController
