--!strict
-- The bait shop window: sell the bag, buy stat upgrades, licenses and bait.
-- Opens from the shop's prompt and closes when you walk away.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Net)
local Balance = require(Shared.Fishing.Balance)
local Species = require(Shared.Catalog.Species)
local Baits = require(Shared.Catalog.Baits)
local Client = script:FindFirstAncestor("Client") :: Instance
local Theme = require(Client.UI.Theme)
local Build = require(Client.UI.Build)
local Toast = require(Client.UI.Toast)
local DataController = require(Client.Common.Controllers.DataController)

local ShopController = {}

local PROMPT_NAME = "LoxShopPrompt"
local CLOSE_RANGE = 24

local STAT_INFO: { { id: string, name: string, blurb: string } } = {
	{ id = "rodPower", name = "Rod Power", blurb = "stronger yanks" },
	{ id = "reelSpeed", name = "Reel Speed", blurb = "faster reeling" },
	{ id = "catchChance", name = "Catch Chance", blurb = "more bites" },
	{ id = "rodLuck", name = "Rod Luck", blurb = "more coin pouches" },
}

local rShop: RemoteEvent
local window: Frame
local tabs: { [string]: Frame } = {}
local tabButtons: { [string]: TextButton } = {}
local current = "Sell"
local shopPart: BasePart? = nil

local function clear(frame: Instance)
	for _, child in frame:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end

local function priceButton(
	parent: Instance,
	text: string,
	enabled: boolean,
	onClick: () -> ()
): TextButton
	local b = Build.button({
		name = "Buy",
		text = text,
		size = UDim2.new(0, 130, 0, 32),
		position = UDim2.new(1, -8, 0.5, 0),
		anchor = Vector2.new(1, 0.5),
		parent = parent,
	})
	b.TextSize = 17
	if not enabled then
		b.TextTransparency = 0.5
		b.AutoButtonColor = false
	end
	b.Activated:Connect(function()
		if enabled then
			onClick()
		end
	end)
	return b
end

local function rowText(row: Frame, title: string, detail: string)
	Build.label({
		name = "Title",
		text = title,
		size = UDim2.new(0.4, 0, 0.55, 0),
		position = UDim2.new(0, 12, 0, 2),
		textSize = 22,
		align = Enum.TextXAlignment.Left,
		parent = row,
	})
	Build.label({
		name = "Detail",
		text = detail,
		size = UDim2.new(1, -170, 0.45, 0),
		position = UDim2.new(0, 12, 0.55, -2),
		textSize = 17,
		color = Theme.color.inkSoft,
		align = Enum.TextXAlignment.Left,
		parent = row,
	})
end

local function renderSell(frame: Frame)
	local inventory = DataController.get("inventory") or {}
	local count, total, kept = 0, 0, 0
	for _, record in inventory do
		if record.kept then
			kept += 1
		else
			local def = Species.byId[record.speciesId]
			if def then
				count += 1
				total += Balance.recordValue(
					def.baseValue,
					def.baseSize,
					record.size,
					record.quality,
					record.variants
				)
			end
		end
	end
	Build.label({
		name = "Offer",
		text = if count > 0
			then `I'll take your {count} fish for {total} coins.`
			else "Nothing to sell right now.",
		size = UDim2.new(1, 0, 0, 60),
		position = UDim2.new(0, 0, 0, 20),
		textSize = 26,
		parent = frame,
	})
	Build.label({
		name = "Kept",
		text = if kept > 0
			then `{kept} kept fish stay in your bag.`
			else "Mark fish as kept in your bag (B) to hold on to them.",
		size = UDim2.new(1, 0, 0, 30),
		position = UDim2.new(0, 0, 0, 84),
		textSize = 18,
		color = Theme.color.inkSoft,
		parent = frame,
	})
	local sell = Build.button({
		name = "SellAll",
		text = "Sell",
		size = UDim2.new(0, 180, 0, 48),
		position = UDim2.new(0.5, 0, 0, 140),
		anchor = Vector2.new(0.5, 0),
		parent = frame,
	})
	sell.TextSize = 26
	sell.Activated:Connect(function()
		if count > 0 then
			rShop:FireServer("sellAll")
		end
	end)
end

local function renderUpgrades(frame: Frame)
	local list = Build.scrollList(frame)
	local stats = DataController.get("stats") or {}
	local money = DataController.get("money") or 0
	for i, info in STAT_INFO do
		local def = Balance.STATS[info.id]
		local level = stats[info.id] or 0
		local row = Build.row(list, 56, i)
		rowText(row, info.name, `Level {level}/{def.maxLevel} · {info.blurb}`)
		if level >= def.maxLevel then
			priceButton(row, "maxed", false, function() end)
		else
			local price = def.price(level)
			priceButton(row, `{price} c`, money >= price, function()
				rShop:FireServer("buyStat", info.id)
			end)
		end
	end
end

local function renderBait(frame: Frame)
	local list = Build.scrollList(frame)
	local licenses = DataController.get("baitLicenses") or {}
	local stock = DataController.get("bait") or {}
	local money = DataController.get("money") or 0
	local order = 0
	for _, bait in Baits.list do
		if bait.infinite then
			continue
		end
		order += 1
		local row = Build.row(list, 56, order)
		local have = stock[bait.id] or 0
		if licenses[bait.id] then
			rowText(row, bait.displayName, `Up to {bait.maxQuality} · you have {have}`)
			local qty = math.min(10, Balance.BAIT_CAP - have)
			local price = qty * bait.unitPrice
			priceButton(
				row,
				if qty > 0 then `{qty} for {price} c` else "full",
				qty > 0 and money >= price,
				function()
					rShop:FireServer("buyBait", { id = bait.id, qty = qty })
				end
			)
		else
			rowText(row, bait.displayName, `License · catches up to {bait.maxQuality}`)
			priceButton(row, `{bait.licensePrice} c`, money >= bait.licensePrice, function()
				rShop:FireServer("buyLicense", bait.id)
			end)
		end
	end
end

local RENDER: { [string]: (Frame) -> () } = {
	Sell = renderSell,
	Upgrades = renderUpgrades,
	Bait = renderBait,
}

local function render()
	for name, frame in tabs do
		frame.Visible = name == current
		tabButtons[name].BackgroundColor3 = if name == current
			then Theme.color.moss
			else Theme.color.paper
	end
	local frame = tabs[current]
	clear(frame)
	RENDER[current](frame)
end

function ShopController.open(part: BasePart?)
	shopPart = part
	window.Visible = true
	render()
end

function ShopController.start()
	rShop = Net.event("ShopRequest")
	local gui = Build.screen("LoxShop", 21)
	local content
	window, content = Build.window({
		name = "Shop",
		title = "Bait & Tackle",
		size = UDim2.new(0.46, 0, 0.62, 0),
		parent = gui,
	})
	local bar = Instance.new("Frame")
	bar.BackgroundTransparency = 1
	bar.Size = UDim2.new(1, 0, 0, 36)
	bar.Parent = content
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Padding = UDim.new(0, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = bar
	for i, name in { "Sell", "Upgrades", "Bait" } do
		local b = Build.button({
			name = name,
			text = name,
			size = UDim2.new(0, 120, 1, 0),
			position = UDim2.new(),
			parent = bar,
		})
		b.LayoutOrder = i
		b.TextSize = 19
		b.Activated:Connect(function()
			current = name
			render()
		end)
		tabButtons[name] = b
		local frame = Instance.new("Frame")
		frame.Name = name
		frame.BackgroundTransparency = 1
		frame.Size = UDim2.new(1, 0, 1, -48)
		frame.Position = UDim2.new(0, 0, 0, 48)
		frame.Visible = false
		frame.Parent = content
		tabs[name] = frame
	end
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	ProximityPromptService.PromptTriggered:Connect(function(prompt)
		if prompt.Name == PROMPT_NAME then
			local parent = prompt.Parent
			ShopController.open(if parent and parent:IsA("BasePart") then parent else nil)
		end
	end)

	Net.event("ShopResult").OnClientEvent:Connect(function(ok: boolean, message: string)
		Toast.show(message, not ok)
	end)

	for _, section in { "inventory", "money", "stats", "bait", "baitLicenses" } do
		DataController.observe(section, function()
			if window.Visible then
				render()
			end
		end)
	end

	-- Close when the player walks away from the counter.
	task.spawn(function()
		while true do
			task.wait(0.5)
			local character = Players.LocalPlayer.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if window.Visible and shopPart and root and root:IsA("BasePart") then
				if (root.Position - shopPart.Position).Magnitude > CLOSE_RANGE then
					window.Visible = false
				end
			end
		end
	end)
end

return ShopController
