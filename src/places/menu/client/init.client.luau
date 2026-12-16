--!strict
-- LoxFishing menu place: client entry point.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Bootstrap = require(ReplicatedStorage.Shared.Bootstrap)

local function controllers(name: string): Instance?
	local folder = script:FindFirstChild(name)
	return folder and folder:FindFirstChild("Controllers")
end

Bootstrap.run("menu/client", {
	controllers("Common"),
	controllers("Gameplay"),
	script:FindFirstChild("Controllers"),
})
