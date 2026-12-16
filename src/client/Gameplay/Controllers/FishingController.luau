--!strict
-- Client side of fishing: input, cast aiming, the reel-and-yank meter, and the
-- catch card. It only sends intents; the server decides every outcome. It runs
-- the shared Minigame locally so the meter responds instantly.
--
-- Controls (one main button, no simultaneous inputs):
--   Toggle rod: Q / gamepad Y / on-screen ROD button
--   Fish:       hold to charge and release to cast; press when the bobber dips;
--               hold to reel; tap repeatedly when the meter is blocked to yank.
--               Mouse left / gamepad R2 / on-screen FISH button

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Net)
local Balance = require(Shared.Fishing.Balance)
local Minigame = require(Shared.Fishing.Minigame)
local RodModel = require(Shared.Fishing.RodModel)
local Client = script:FindFirstAncestor("Client") :: Instance
local Theme = require(Client.UI.Theme)
local Build = require(Client.UI.Build)

type Phase = "Off" | "Ready" | "Charging" | "Waiting" | "Bite" | "Reeling"

local FishingController = {}

local player = Players.LocalPlayer
local phase: Phase = "Off"
local chargeStart = 0
local fishHeld = false
local game_: Minigame.State? = nil
local bobberPos: Vector3? = nil

-- Remotes
local rEquip: RemoteEvent
local rCast: RemoteEvent
local rReel: RemoteEvent
local rYank: RemoteEvent
local rCancel: RemoteEvent

-- UI refs
local gui: ScreenGui
local hint: TextLabel
local chargeBar: Frame
local chargeFill: Frame
local meter: Frame
local meterFill: Frame
local meterSpots: Frame
local biteMark: BillboardGui
local card: Frame
local toast: TextLabel
local touchButtons: Frame
local aimMarker: Part

-- Input
local fishAction: InputAction
local rodAction: InputAction

local CHARGE_TIME = 1.1

--[[ Helpers ]]

local function root(): BasePart?
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function bindingLabel(action: InputAction): string
	local binding = action.PreferredBinding
	if binding and binding.DisplayName ~= "" then
		return binding.DisplayName
	elseif binding and binding.KeyCode ~= Enum.KeyCode.None then
		return UserInputService:GetStringForKeyCode(binding.KeyCode) ~= ""
				and UserInputService:GetStringForKeyCode(binding.KeyCode)
			or binding.KeyCode.Name
	end
	return "FISH"
end

local function setHint(text: string)
	hint.Text = text
	hint.Visible = text ~= ""
end

local function showToast(text: string)
	toast.Text = text
	toast.Visible = true
	toast.TextTransparency = 0
	task.delay(2.2, function()
		if toast.Text == text then
			TweenService:Create(toast, TweenInfo.new(0.4), { TextTransparency = 1 }):Play()
		end
	end)
end

local function refreshHint()
	local fish = bindingLabel(fishAction)
	local rod = bindingLabel(rodAction)
	if phase == "Off" then
		setHint(`{rod}: take out your rod`)
	elseif phase == "Ready" then
		setHint(`Hold {fish} to cast · {rod}: put rod away`)
	elseif phase == "Charging" then
		setHint("Release to cast")
	elseif phase == "Waiting" then
		setHint(`Waiting for a bite… ({fish} to reel in)`)
	elseif phase == "Bite" then
		setHint(`A bite! Press {fish}!`)
	elseif phase == "Reeling" then
		local g = game_
		if g and Minigame.canYank(g) then
			setHint(`Tap {fish} to yank!`)
		else
			setHint(`Hold {fish} to reel`)
		end
	end
end

local function setPhase(p: Phase)
	phase = p
	chargeBar.Visible = p == "Charging"
	aimMarker.Transparency = if p == "Charging" then 0.35 else 1
	meter.Visible = p == "Reeling"
	biteMark.Enabled = p == "Bite"
	refreshHint()
end

--[[ Aim ]]

local function aimPoint(power: number): Vector3?
	local r = root()
	if not r then
		return nil
	end
	local look = workspace.CurrentCamera.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 1e-3 then
		flat = Vector3.new(r.CFrame.LookVector.X, 0, r.CFrame.LookVector.Z)
	end
	flat = flat.Unit
	local distance = Balance.MIN_CAST_DISTANCE
		+ (Balance.MAX_CAST_DISTANCE - Balance.MIN_CAST_DISTANCE) * power
	local target = r.Position + flat * distance
	-- Drop onto whatever is below (water or ground) for the marker.
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character :: Instance, aimMarker }
	local hit = workspace:Raycast(target + Vector3.new(0, 30, 0), Vector3.new(0, -80, 0), params)
	return if hit then hit.Position else target
end

local function currentPower(): number
	local t = (os.clock() - chargeStart) / CHARGE_TIME
	return math.clamp(t, 0, 1)
end

local function nearestBobber(): BasePart?
	local best: BasePart?, bestDist = nil, math.huge
	for _, b in CollectionService:GetTagged(RodModel.BOBBER_TAG) do
		if b:IsA("BasePart") and bobberPos then
			local d = (b.Position - bobberPos).Magnitude
			if d < bestDist then
				best, bestDist = b, d
			end
		end
	end
	return best
end

--[[ Minigame UI ]]

local spotLabels: { TextLabel } = {}

local function buildSpots(state: Minigame.State)
	for _, l in spotLabels do
		l:Destroy()
	end
	table.clear(spotLabels)
	for i, spot in state.spots do
		local marker = Build.label({
			name = `Spot{i}`,
			text = tostring(spot.remaining),
			size = UDim2.fromOffset(34, 34),
			position = UDim2.fromScale(spot.at, 0.5),
			anchor = Vector2.new(0.5, 0.5),
			textSize = 20,
			heading = true,
			color = Theme.color.paper,
			parent = meterSpots,
		})
		marker.BackgroundTransparency = 0
		marker.BackgroundColor3 = Theme.color.rust
		Build.corner(marker, UDim.new(1, 0))
		Build.stroke(marker, Theme.color.ink, 2)
		table.insert(spotLabels, marker)
	end
end

local function renderMeter()
	local g = game_
	if not g then
		return
	end
	meterFill.Size = UDim2.fromScale(g.progress, 1)
	for i, spot in g.spots do
		local l = spotLabels[i]
		if l then
			l.Text = tostring(math.ceil(spot.remaining))
			l.Visible = spot.remaining > 0
		end
	end
end

--[[ Catch card ]]

local function showCatch(p: { [string]: any })
	local title = card:FindFirstChild("Title") :: TextLabel
	local quality = card:FindFirstChild("Quality") :: TextLabel
	local details = card:FindFirstChild("Details") :: TextLabel
	local tags = card:FindFirstChild("Tags") :: TextLabel

	local variants: { string } = p.variants or {}
	local prefix = if #variants > 0 then table.concat(variants, " ") .. " " else ""
	title.Text = prefix .. p.displayName
	quality.Text = p.quality
	quality.BackgroundColor3 = Theme.quality[p.quality] or Theme.color.inkSoft
	details.Text = string.format("%.1f cm  ·  worth %d coins", p.size, p.value)

	local t = {}
	if p.newSpecies then
		table.insert(t, "New species!")
	elseif p.newQuality then
		table.insert(t, `First {p.quality}!`)
	end
	if p.newVariant then
		table.insert(t, "New variant!")
	end
	if (p.coins or 0) > 0 then
		table.insert(t, `Found a coin pouch: +{p.coins}`)
	end
	if not p.stored then
		table.insert(t, "Inventory full: logged in journal only")
	end
	tags.Text = table.concat(t, "   ")

	card.BackgroundColor3 = if #variants > 0
		then (Theme.variant[variants[1]] or Theme.color.paper):Lerp(Theme.color.paper, 0.75)
		else Theme.color.paper

	card.Visible = true
	card.Position = UDim2.new(0.5, 0, 0.42, 30)
	TweenService
		:Create(card, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Position = UDim2.fromScale(0.5, 0.42),
		})
		:Play()
	local shown = os.clock()
	card:SetAttribute("Shown", shown)
	task.delay(4.5, function()
		if card:GetAttribute("Shown") == shown then
			card.Visible = false
		end
	end)
end

--[[ Server events ]]

local function onServerEvent(kind: string, payload: { [string]: any }?)
	if kind == "Equipped" then
		setPhase("Ready")
	elseif kind == "Unequipped" then
		setPhase("Off")
	elseif kind == "Cast" then
		bobberPos = payload and payload.position
		setPhase("Waiting")
	elseif kind == "Bite" then
		biteMark.Adornee = nearestBobber()
		setPhase("Bite")
	elseif kind == "Missed" then
		showToast("It got away before you hooked it.")
		setPhase("Waiting")
	elseif kind == "Reel" and payload then
		game_ = Minigame.new(payload.spots, payload.reelSpeed, payload.power)
		buildSpots(game_ :: Minigame.State)
		setPhase("Reeling")
	elseif kind == "Caught" and payload then
		game_ = nil
		setPhase("Ready")
		showCatch(payload)
	elseif kind == "Reset" then
		game_ = nil
		local reason = payload and payload.reason
		if reason == "Escaped" then
			showToast("The fish slipped away…")
		elseif reason == "NoWater" then
			showToast("That's not water.")
		elseif reason == "MovedAway" then
			showToast("You walked away from your line.")
		end
		if phase ~= "Off" then
			setPhase("Ready")
		end
	end
end

--[[ Input ]]

local function onFishPressed()
	fishHeld = true
	if phase == "Ready" then
		chargeStart = os.clock()
		setPhase("Charging")
	elseif phase == "Waiting" then
		rCancel:FireServer()
	elseif phase == "Bite" then
		rReel:FireServer(true)
	elseif phase == "Reeling" then
		local g = game_
		if g and Minigame.canYank(g) then
			Minigame.yank(g, os.clock())
			rYank:FireServer()
		end
		rReel:FireServer(true)
	end
end

local function onFishReleased()
	fishHeld = false
	if phase == "Charging" then
		local target = aimPoint(currentPower())
		setPhase("Ready")
		if target then
			rCast:FireServer(target)
		end
	elseif phase == "Reeling" then
		rReel:FireServer(false)
	end
end

local function onRodPressed()
	if phase == "Off" then
		rEquip:FireServer(true)
	elseif phase == "Ready" or phase == "Waiting" or phase == "Charging" then
		rEquip:FireServer(false)
	end
end

local function makeAction(
	context: InputContext,
	name: string,
	keyboard: Enum.KeyCode,
	gamepad: Enum.KeyCode,
	button: GuiButton
): InputAction
	local action = Instance.new("InputAction")
	action.Name = name
	action.Type = Enum.InputActionType.Bool
	local kb = Instance.new("InputBinding")
	kb.Name = "Keyboard"
	kb.KeyCode = keyboard
	kb.Parent = action
	local gp = Instance.new("InputBinding")
	gp.Name = "Gamepad"
	gp.KeyCode = gamepad
	gp.Parent = action
	local touch = Instance.new("InputBinding")
	touch.Name = "Touch"
	touch.UIButton = button
	touch.Parent = action
	action.Parent = context
	return action
end

--[[ UI construction ]]

local function buildUi()
	gui = Build.screen("FishingUI", 5)

	hint = Build.label({
		name = "Hint",
		text = "",
		size = UDim2.new(0, 520, 0, 30),
		position = UDim2.new(0.5, 0, 1, -26),
		anchor = Vector2.new(0.5, 1),
		textSize = 22,
		color = Theme.color.paper,
		parent = gui,
	})
	local hs = Instance.new("UIStroke")
	hs.Color = Theme.color.shadow
	hs.Thickness = 1.5
	hs.Parent = hint

	toast = Build.label({
		name = "Toast",
		text = "",
		size = UDim2.new(0, 520, 0, 30),
		position = UDim2.new(0.5, 0, 0.3, 0),
		anchor = Vector2.new(0.5, 0.5),
		textSize = 24,
		color = Theme.color.paper,
		parent = gui,
	})
	toast.Visible = false
	local ts = Instance.new("UIStroke")
	ts.Color = Theme.color.shadow
	ts.Thickness = 1.5
	ts.Parent = toast

	chargeBar = Build.panel({
		name = "Charge",
		size = UDim2.fromOffset(220, 18),
		position = UDim2.new(0.5, 0, 1, -70),
		anchor = Vector2.new(0.5, 1),
		parent = gui,
	})
	chargeFill = Instance.new("Frame")
	chargeFill.Name = "Fill"
	chargeFill.BackgroundColor3 = Theme.color.moss
	chargeFill.BorderSizePixel = 0
	chargeFill.Size = UDim2.fromScale(0, 1)
	Build.corner(chargeFill)
	chargeFill.Parent = chargeBar
	chargeBar.Visible = false

	meter = Build.panel({
		name = "Meter",
		size = UDim2.new(0.5, 0, 0, 30),
		position = UDim2.new(0.5, 0, 1, -76),
		anchor = Vector2.new(0.5, 1),
		parent = gui,
	})
	local sizeLimit = Instance.new("UISizeConstraint")
	sizeLimit.MaxSize = Vector2.new(620, 30)
	sizeLimit.MinSize = Vector2.new(260, 30)
	sizeLimit.Parent = meter
	meterFill = Instance.new("Frame")
	meterFill.Name = "Fill"
	meterFill.BackgroundColor3 = Theme.color.water
	meterFill.BorderSizePixel = 0
	meterFill.Size = UDim2.fromScale(0, 1)
	Build.corner(meterFill)
	meterFill.Parent = meter
	meterSpots = Instance.new("Frame")
	meterSpots.Name = "Spots"
	meterSpots.BackgroundTransparency = 1
	meterSpots.Size = UDim2.fromScale(1, 1)
	meterSpots.Parent = meter
	meter.Visible = false

	card = Build.panel({
		name = "CatchCard",
		size = UDim2.fromOffset(380, 168),
		position = UDim2.fromScale(0.5, 0.42),
		anchor = Vector2.new(0.5, 0.5),
		parent = gui,
	})
	Build.padding(card, 14)
	Build.label({
		name = "Caught",
		text = "You caught",
		size = UDim2.new(1, 0, 0, 22),
		textSize = 20,
		color = Theme.color.inkSoft,
		parent = card,
	})
	Build.label({
		name = "Title",
		text = "",
		size = UDim2.new(1, 0, 0, 36),
		position = UDim2.fromOffset(0, 22),
		textSize = 30,
		heading = true,
		parent = card,
	})
	local quality = Build.label({
		name = "Quality",
		text = "",
		size = UDim2.fromOffset(120, 26),
		position = UDim2.new(0.5, 0, 0, 64),
		anchor = Vector2.new(0.5, 0),
		textSize = 20,
		heading = true,
		color = Theme.color.paper,
		parent = card,
	})
	quality.BackgroundTransparency = 0
	Build.corner(quality, UDim.new(1, 0))
	Build.label({
		name = "Details",
		text = "",
		size = UDim2.new(1, 0, 0, 24),
		position = UDim2.fromOffset(0, 96),
		textSize = 22,
		parent = card,
	})
	Build.label({
		name = "Tags",
		text = "",
		size = UDim2.new(1, 0, 0, 22),
		position = UDim2.fromOffset(0, 120),
		textSize = 19,
		color = Theme.color.rust,
		parent = card,
	})
	card.Visible = false
	local closeHit = Instance.new("TextButton")
	closeHit.BackgroundTransparency = 1
	closeHit.Text = ""
	closeHit.Size = UDim2.fromScale(1, 1)
	closeHit.Parent = card
	closeHit.Activated:Connect(function()
		card.Visible = false
	end)

	-- On-screen buttons (shown for touch).
	touchButtons = Instance.new("Frame")
	touchButtons.Name = "TouchButtons"
	touchButtons.BackgroundTransparency = 1
	touchButtons.Size = UDim2.fromOffset(200, 200)
	touchButtons.Position = UDim2.new(1, -20, 1, -150)
	touchButtons.AnchorPoint = Vector2.new(1, 1)
	touchButtons.Parent = gui
	Build.button({
		name = "Fish",
		text = "FISH",
		size = UDim2.fromOffset(96, 96),
		position = UDim2.new(1, 0, 1, 0),
		anchor = Vector2.new(1, 1),
		parent = touchButtons,
	})
	Build.button({
		name = "Rod",
		text = "ROD",
		size = UDim2.fromOffset(64, 64),
		position = UDim2.new(1, -110, 1, 0),
		anchor = Vector2.new(1, 1),
		parent = touchButtons,
	})

	biteMark = Instance.new("BillboardGui")
	biteMark.Name = "BiteMark"
	biteMark.Size = UDim2.fromOffset(60, 60)
	biteMark.StudsOffset = Vector3.new(0, 2.5, 0)
	biteMark.AlwaysOnTop = true
	biteMark.Enabled = false
	Build.label({
		name = "Bang",
		text = "!",
		size = UDim2.fromScale(1, 1),
		textSize = 54,
		heading = true,
		color = Theme.color.rust,
		parent = biteMark,
	})
	biteMark.Parent = gui

	aimMarker = Instance.new("Part")
	aimMarker.Name = "LoxAimMarker"
	aimMarker.Shape = Enum.PartType.Cylinder
	aimMarker.Size = Vector3.new(0.15, 3, 3)
	aimMarker.Anchored = true
	aimMarker.CanCollide = false
	aimMarker.CanQuery = false
	aimMarker.CanTouch = false
	aimMarker.Material = Enum.Material.Neon
	aimMarker.Color = Theme.color.paper
	aimMarker.Transparency = 1
	aimMarker.Parent = workspace

	gui.Parent = player:WaitForChild("PlayerGui")
end

local function updateTouchVisibility()
	touchButtons.Visible = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	refreshHint()
end

--[[ Lifecycle ]]

function FishingController.init()
	rEquip = Net.event("FishingEquip")
	rCast = Net.event("FishingCast")
	rReel = Net.event("FishingReel")
	rYank = Net.event("FishingYank")
	rCancel = Net.event("FishingCancel")
end

function FishingController.start()
	buildUi()

	local context = Instance.new("InputContext")
	context.Name = "FishingContext"
	context.Priority = 2000
	context.Sink = false
	fishAction = makeAction(
		context,
		"Fish",
		Enum.KeyCode.MouseLeftButton,
		Enum.KeyCode.ButtonR2,
		touchButtons:FindFirstChild("Fish") :: GuiButton
	)
	rodAction = makeAction(
		context,
		"ToggleRod",
		Enum.KeyCode.Q,
		Enum.KeyCode.ButtonY,
		touchButtons:FindFirstChild("Rod") :: GuiButton
	)
	context.Parent = player:WaitForChild("PlayerScripts")

	fishAction.Pressed:Connect(onFishPressed)
	fishAction.Released:Connect(onFishReleased)
	rodAction.Pressed:Connect(onRodPressed)
	fishAction:GetPropertyChangedSignal("PreferredBinding"):Connect(refreshHint)

	Net.event("FishingEvent").OnClientEvent:Connect(onServerEvent)

	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(updateTouchVisibility)
	updateTouchVisibility()
	setPhase("Off")

	player.CharacterAdded:Connect(function()
		game_ = nil
		setPhase("Off")
	end)

	RunService.RenderStepped:Connect(function(dt)
		if phase == "Charging" then
			local power = currentPower()
			chargeFill.Size = UDim2.fromScale(power, 1)
			local target = aimPoint(power)
			if target then
				aimMarker.CFrame = CFrame.new(target + Vector3.new(0, 0.1, 0))
					* CFrame.Angles(0, 0, math.rad(90))
			end
		elseif phase == "Reeling" then
			local g = game_
			if g then
				local wasBlocked = Minigame.canYank(g)
				Minigame.step(g, dt, fishHeld)
				renderMeter()
				if wasBlocked ~= Minigame.canYank(g) then
					refreshHint()
				end
			end
		end
	end)
end

return FishingController
