--!strict
-- LoxFishing camp place: client entry point.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Bootstrap = require(ReplicatedStorage.Shared.Bootstrap)

Bootstrap.run("camp/client", {
	script:FindFirstChild("Common") and (script :: any).Common:FindFirstChild("Controllers"),
	script:FindFirstChild("Controllers"),
})
