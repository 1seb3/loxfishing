--!strict
-- LoxFishing menu place: server entry point.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Bootstrap = require(ReplicatedStorage.Shared.Bootstrap)

Bootstrap.run("menu/server", {
	script:FindFirstChild("Common") and (script :: any).Common:FindFirstChild("Systems"),
	script:FindFirstChild("Systems"),
})
