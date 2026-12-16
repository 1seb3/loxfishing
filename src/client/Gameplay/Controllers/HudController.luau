--!strict
-- The always-on HUD in World and Camp: a coin purse and a small way back to
-- the Menu. Kept to one corner so the lake stays the focus.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Client = script:FindFirstAncestor("Client") :: Instance
local Theme = require(Client.UI.Theme)
local Build = require(Client.UI.Build)
local Toast = require(Client.UI.Toast)
local DataController = require(Client.Common.Controllers.DataController)
local RouteController = require(Client.Common.Controllers.RouteController)
local BagController = require(script.Parent.BagController)

local HudController = {}

function HudController.start()
	local gui = Build.screen("LoxHud", 5)

	local purse = Build.panel({
		name = "Purse",
		size = UDim2.new(0, 150, 0, 40),
		position = UDim2.new(0, 16, 0, 12),
		parent = gui,
	})
	Build.corner(purse, UDim.new(1, 0))
	local coins = Build.label({
		name = "Coins",
		text = "",
		size = UDim2.fromScale(1, 1),
		textSize = 24,
		heading = true,
		parent = purse,
	})

	local menu = Build.button({
		name = "Menu",
		text = "Menu",
		size = UDim2.new(0, 84, 0, 34),
		position = UDim2.new(0, 176, 0, 15),
		parent = gui,
	})
	menu.TextSize = 18
	menu.Activated:Connect(function()
		RouteController.go("Menu")
	end)

	local bag = Build.button({
		name = "Bag",
		text = "Bag",
		size = UDim2.new(0, 84, 0, 34),
		position = UDim2.new(0, 268, 0, 15),
		parent = gui,
	})
	bag.TextSize = 18
	bag.Activated:Connect(BagController.toggle)

	RouteController.Failed:Connect(function(message)
		Toast.show(message, true)
	end)

	local shown = -1
	DataController.observe("money", function(value)
		local money = value or 0
		coins.Text = `{money} c`
		if shown >= 0 and money ~= shown then
			local s = Instance.new("UIScale")
			s.Scale = 1.15
			s.Parent = purse
			TweenService:Create(s, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Scale = 1 }):Play()
			task.delay(0.35, s.Destroy, s)
		end
		shown = money
	end)

	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	coins.TextColor3 = Theme.color.ink
end

return HudController
