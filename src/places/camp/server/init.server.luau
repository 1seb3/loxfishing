--!strict
-- LoxFishing camp place: server entry point.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Bootstrap = require(ReplicatedStorage.Shared.Bootstrap)

local function systems(name: string): Instance?
	local folder = script:FindFirstChild(name)
	return folder and folder:FindFirstChild("Systems")
end

Bootstrap.run("camp/server", {
	systems("Common"),
	systems("Gameplay"),
	script:FindFirstChild("Systems"),
})
