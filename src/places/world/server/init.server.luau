--!strict
-- LoxFishing world place: server entry point.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Bootstrap = require(ReplicatedStorage.Shared.Bootstrap)

Bootstrap.run("world/server", {
	script:FindFirstChild("Common") and (script :: any).Common:FindFirstChild("Systems"),
	script:FindFirstChild("Systems"),
})
