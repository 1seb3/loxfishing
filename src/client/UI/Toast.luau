--!strict
-- One shared, gentle message line near the bottom of the screen.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Theme = require(script.Parent.Theme)
local Build = require(script.Parent.Build)

local Toast = {}

local label: TextLabel? = nil

local function get(): TextLabel
	if label then
		return label
	end
	local gui = Build.screen("LoxToast", 50)
	local l = Build.label({
		name = "Toast",
		text = "",
		size = UDim2.new(0.6, 0, 0, 36),
		position = UDim2.new(0.5, 0, 1, -150),
		anchor = Vector2.new(0.5, 1),
		textSize = 26,
		color = Theme.color.paper,
		parent = gui,
	})
	local stroke = Instance.new("UIStroke")
	stroke.Color = Theme.color.shadow
	stroke.Thickness = 2
	stroke.Parent = l
	l.TextTransparency = 1
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	label = l
	return l
end

function Toast.show(text: string, bad: boolean?)
	local l = get()
	l.Text = text
	l.TextColor3 = if bad then Theme.color.rust else Theme.color.paper
	l.TextTransparency = 0
	task.delay(2.6, function()
		if l.Text == text then
			TweenService:Create(l, TweenInfo.new(0.5), { TextTransparency = 1 }):Play()
		end
	end)
end

return Toast
