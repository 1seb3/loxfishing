--!strict
-- LoxFishing world place: client entry point.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Bootstrap = require(ReplicatedStorage.Shared.Bootstrap)

Bootstrap.run("world/client", {
	script:FindFirstChild("Common") and (script :: any).Common:FindFirstChild("Controllers"),
	script:FindFirstChild("Controllers"),
})
