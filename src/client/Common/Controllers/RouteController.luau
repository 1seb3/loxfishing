--!strict
-- Client side of travelling between places: asks the server to route, fades
-- the screen while leaving, and explains failures. Any screen calls go().

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Net = require(ReplicatedStorage.Shared.Net)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local Client = script:FindFirstAncestor("Client") :: Instance
local Theme = require(Client.UI.Theme)
local Build = require(Client.UI.Build)

local RouteController = {}

-- Fired with a message when a trip fails, so screens can re-enable buttons.
RouteController.Failed = Signal.new() :: Signal.Signal<string>

local rRequest: RemoteEvent
local veil: Frame
local caption: TextLabel
local leaving = false

local DEST_TEXT: { [string]: string } = {
	World = "Heading to the lake...",
	Camp = "Walking to your camp...",
	Menu = "Back to the start...",
}

local function fade(visible: boolean)
	TweenService
		:Create(veil, TweenInfo.new(0.6), { BackgroundTransparency = if visible then 0 else 1 })
		:Play()
	TweenService
		:Create(caption, TweenInfo.new(0.6), { TextTransparency = if visible then 0 else 1 })
		:Play()
end

function RouteController.isLeaving(): boolean
	return leaving
end

function RouteController.go(dest: string)
	if leaving then
		return
	end
	leaving = true
	caption.Text = DEST_TEXT[dest] or "Travelling..."
	fade(true)
	rRequest:FireServer(dest)
	-- If the server never answers (rate limit, refused), recover.
	task.delay(20, function()
		if leaving then
			leaving = false
			fade(false)
			RouteController.Failed:Fire("That took too long. Try again.")
		end
	end)
end

function RouteController.init()
	rRequest = Net.event("RouteRequest")

	local gui = Build.screen("LoxRoute", 100)
	gui.IgnoreGuiInset = true
	veil = Instance.new("Frame")
	veil.Name = "Veil"
	veil.Size = UDim2.fromScale(1, 1)
	veil.BackgroundColor3 = Theme.color.shadow
	veil.BackgroundTransparency = 1
	veil.BorderSizePixel = 0
	veil.Parent = gui
	caption = Build.label({
		name = "Caption",
		text = "",
		size = UDim2.new(1, 0, 0, 40),
		position = UDim2.fromScale(0.5, 0.5),
		anchor = Vector2.new(0.5, 0.5),
		textSize = 30,
		color = Theme.color.paper,
		parent = veil,
	})
	caption.TextTransparency = 1
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	Net.event("RouteStatus").OnClientEvent:Connect(function(state: string, detail: string?)
		if state == "Leaving" then
			-- A server-started trip (e.g. JoinGate) also fades.
			if not leaving then
				leaving = true
				caption.Text = DEST_TEXT[detail or ""] or "Travelling..."
				fade(true)
			end
		elseif state == "Failed" then
			leaving = false
			fade(false)
			RouteController.Failed:Fire(detail or "That trip didn't work out.")
		end
	end)
end

return RouteController
