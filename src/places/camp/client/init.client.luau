--!strict
-- LoxFishing camp place: client entry point.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Bootstrap = require(ReplicatedStorage.Shared.Bootstrap)
require(ReplicatedStorage.Shared.Routing).setCurrent("Camp")

local function controllers(name: string): Instance?
	local folder = script:FindFirstChild(name)
	return folder and folder:FindFirstChild("Controllers")
end

Bootstrap.run("camp/client", {
	controllers("Common"),
	controllers("Gameplay"),
	script:FindFirstChild("Controllers"),
})
