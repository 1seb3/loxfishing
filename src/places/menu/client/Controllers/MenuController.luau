--!strict
-- The main menu: LoxFishing's entrance. A paper sign on the left over a calm
-- camera shot of the lake. Two main choices; later systems (campsites,
-- friends, profile, settings) sit in one quiet row underneath.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TeleportService = game:GetService("TeleportService")
local TweenService = game:GetService("TweenService")

local Routing = require(ReplicatedStorage.Shared.Routing)
local Client = script:FindFirstAncestor("Client") :: Instance
local Theme = require(Client.UI.Theme)
local Build = require(Client.UI.Build)
local DataController = require(Client.Common.Controllers.DataController)
local RouteController = require(Client.Common.Controllers.RouteController)

local MenuController = {}

local player = Players.LocalPlayer
local note: TextLabel
local buttons: { TextButton } = {}

local function setEnabled(enabled: boolean)
	for _, b in buttons do
		b.Active = enabled
		b.AutoButtonColor = enabled
		b.TextTransparency = if enabled then 0 else 0.5
	end
end

local function showNote(text: string)
	note.Text = text
	note.Visible = text ~= ""
end

local function placeCamera()
	local camera = workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Scriptable
	local marker = workspace:FindFirstChild("MenuCamera")
	local base = if marker and marker:IsA("BasePart")
		then marker.CFrame
		else CFrame.lookAt(Vector3.new(-38, 14, 30), Vector3.new(0, 0, -30))
	camera.CFrame = base
	-- Very slow drift so the scene feels alive.
	local t = 0
	game:GetService("RunService").RenderStepped:Connect(function(dt)
		t += dt
		camera.CFrame = base * CFrame.new(math.sin(t * 0.07) * 1.5, math.sin(t * 0.11) * 0.4, 0)
	end)
end

local function mainButton(
	parent: Instance,
	text: string,
	order: number,
	onClick: () -> ()
): TextButton
	local b = Build.button({
		name = text,
		text = text,
		size = UDim2.new(1, 0, 0, 54),
		position = UDim2.new(),
		parent = parent,
	})
	b.TextSize = 28
	b.LayoutOrder = order
	b.Activated:Connect(function()
		if b.Active then
			onClick()
		end
	end)
	table.insert(buttons, b)
	return b
end

local function soonButton(parent: Instance, text: string, order: number)
	local b = Instance.new("TextLabel")
	b.Name = text
	b.Text = text
	b.LayoutOrder = order
	b.Size = UDim2.new(0.25, -6, 1, 0)
	b.BackgroundTransparency = 1
	b.FontFace = Theme.font.body
	b.TextSize = 20
	b.TextColor3 = Theme.color.inkSoft
	b.TextTransparency = 0.3
	b.Parent = parent
end

local function buildStats(parent: Instance)
	local card = Build.panel({
		name = "Stats",
		size = UDim2.new(1, 0, 0, 64),
		position = UDim2.new(0, 0, 1, 0),
		anchor = Vector2.new(0, 1),
		parent = parent,
	})
	card.BackgroundColor3 = Theme.color.paperDark
	local text = Build.label({
		name = "Text",
		text = "",
		size = UDim2.fromScale(1, 1),
		textSize = 22,
		parent = card,
	})
	local function refresh()
		local money = DataController.get("money") or 0
		local inv = DataController.get("inventory") or {}
		local journal = DataController.get("journal") or {}
		local species = 0
		for _ in journal do
			species += 1
		end
		text.Text = `{money} coins  ·  {#inv} fish in bag  ·  {species} species found`
	end
	DataController.observe("money", refresh)
	DataController.observe("inventory", refresh)
	DataController.observe("journal", refresh)
end

local function build()
	local gui = Build.screen("LoxMenu", 10)
	local sign = Build.panel({
		name = "Sign",
		size = UDim2.new(0, 420, 0, 470),
		position = UDim2.new(0, 60, 0.5, 0),
		anchor = Vector2.new(0, 0.5),
		parent = gui,
	})
	sign.Rotation = -1.5
	Build.padding(sign, 26)
	local scale = Instance.new("UIScale")
	scale.Parent = sign
	local function fit()
		local h = workspace.CurrentCamera.ViewportSize.Y
		scale.Scale = math.clamp(h / 720, 0.6, 1.2)
	end
	fit()
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)

	Build.label({
		name = "Title",
		text = "LoxFishing",
		size = UDim2.new(1, 0, 0, 64),
		textSize = 58,
		heading = true,
		parent = sign,
	})
	Build.label({
		name = "Tagline",
		text = "a quiet lake, a few friends, and whatever bites",
		size = UDim2.new(1, 0, 0, 26),
		position = UDim2.new(0, 0, 0, 66),
		textSize = 20,
		color = Theme.color.inkSoft,
		parent = sign,
	})

	local list = Instance.new("Frame")
	list.Name = "Main"
	list.BackgroundTransparency = 1
	list.Size = UDim2.new(1, 0, 0, 124)
	list.Position = UDim2.new(0, 0, 0, 112)
	list.Parent = sign
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 14)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list

	mainButton(list, "Go fishing", 1, function()
		RouteController.go("World")
	end)
	mainButton(list, "My camp", 2, function()
		RouteController.go("Camp")
	end)

	local row = Instance.new("Frame")
	row.Name = "Later"
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, 0, 0, 30)
	row.Position = UDim2.new(0, 0, 0, 250)
	row.Parent = sign
	local rowLayout = Instance.new("UIListLayout")
	rowLayout.FillDirection = Enum.FillDirection.Horizontal
	rowLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	rowLayout.Padding = UDim.new(0, 8)
	rowLayout.SortOrder = Enum.SortOrder.LayoutOrder
	rowLayout.Parent = row
	soonButton(row, "Campsites", 1)
	soonButton(row, "Friends", 2)
	soonButton(row, "Profile", 3)
	soonButton(row, "Settings", 4)

	note = Build.label({
		name = "Note",
		text = "",
		size = UDim2.new(1, 0, 0, 52),
		position = UDim2.new(0, 0, 0, 290),
		textSize = 19,
		color = Theme.color.rust,
		parent = sign,
	})
	note.Visible = false

	buildStats(sign)

	gui.Parent = player:WaitForChild("PlayerGui")
	sign.Position = UDim2.new(0, -480, 0.5, 0)
	TweenService
		:Create(sign, TweenInfo.new(0.8, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Position = UDim2.new(0, 60, 0.5, 0),
		})
		:Play()
end

function MenuController.start()
	placeCamera()
	build()
	setEnabled(false)
	RouteController.Failed:Connect(function(message)
		showNote(message)
		setEnabled(true)
	end)

	local data = TeleportService:GetLocalPlayerTeleportData()
	local reason = typeof(data) == "table" and (data :: any).reason
	if typeof(reason) == "string" then
		showNote(Routing.REASONS[reason] or "")
	end

	DataController.waitUntilLoaded()
	setEnabled(true)
end

return MenuController
