--!strict
-- Single registry of every remote in the game. Add a name here, and the server
-- creates it at startup; clients look it up by the same name. Every server
-- handler must validate its arguments (see roblox-security).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local EVENTS = {
	-- Data
	"DataRequestSnapshot", -- client -> server: ask for the full snapshot once ready
	"DataSnapshot", -- server -> client: { [section]: value }
	"DataSection", -- server -> client: (section, value)

	-- Fishing (client -> server)
	"FishingEquip", -- (equip: boolean)
	"FishingCast", -- (landing: Vector3)
	"FishingReel", -- (down: boolean)
	"FishingYank", -- ()
	"FishingCancel", -- ()
	-- Fishing (server -> client)
	"FishingEvent", -- (kind: string, payload: table?)

	-- Shop and bag
	"ShopRequest", -- client -> server: (action: string, arg: any)
	"ShopResult", -- server -> client: (ok: boolean, message: string)

	-- Routing
	"RouteRequest", -- client -> server: (dest: "World" | "Camp" | "Menu")
	"RouteStatus", -- server -> client: ("Leaving" | "Failed", detail: string?)
}

local FOLDER_NAME = "Remotes"

local Net = {}

local function folder(): Folder
	if RunService:IsServer() then
		local existing = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
		if existing then
			return existing :: Folder
		end
		local f = Instance.new("Folder")
		f.Name = FOLDER_NAME
		for _, name in EVENTS do
			local remote = Instance.new("RemoteEvent")
			remote.Name = name
			remote.Parent = f
		end
		f.Parent = ReplicatedStorage
		return f
	end
	return ReplicatedStorage:WaitForChild(FOLDER_NAME) :: Folder
end

function Net.event(name: string): RemoteEvent
	assert(table.find(EVENTS, name), `unknown remote {name}`)
	local remote = folder():WaitForChild(name, 10)
	assert(remote and remote:IsA("RemoteEvent"), `remote {name} missing`)
	return remote
end

return Net
