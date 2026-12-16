--!strict
-- The bag: every fish you're carrying (each catch is its own entry), which
-- ones you're keeping, and which bait is on the hook. Open with B, gamepad X,
-- or the Bag button.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Net)
local Balance = require(Shared.Fishing.Balance)
local Species = require(Shared.Catalog.Species)
local Baits = require(Shared.Catalog.Baits)
local Client = script:FindFirstAncestor("Client") :: Instance
local Theme = require(Client.UI.Theme)
local Build = require(Client.UI.Build)
local DataController = require(Client.Common.Controllers.DataController)

local BagController = {}

local rShop: RemoteEvent
local window: Frame
local summary: TextLabel
local baitRow: Frame
local list: ScrollingFrame
local dirty = true

local function valueOf(record: { [string]: any }): number
	local def = Species.byId[record.speciesId]
	if not def then
		return 0
	end
	return Balance.recordValue(
		def.baseValue,
		def.baseSize,
		record.size,
		record.quality,
		record.variants
	)
end

local function fishRow(record: { [string]: any }, order: number)
	local def = Species.byId[record.speciesId]
	local row = Build.row(list, 44, order)
	local dot = Instance.new("Frame")
	dot.Size = UDim2.new(0, 14, 0, 14)
	dot.Position = UDim2.new(0, 12, 0.5, 0)
	dot.AnchorPoint = Vector2.new(0, 0.5)
	dot.BackgroundColor3 = Theme.quality[record.quality] or Theme.color.inkSoft
	dot.BorderSizePixel = 0
	Build.corner(dot, UDim.new(1, 0))
	dot.Parent = row

	local variants = if #record.variants > 0
		then " · " .. table.concat(record.variants, ", ")
		else ""
	local name = Build.label({
		name = "Name",
		text = `{def and def.displayName or record.speciesId}`,
		size = UDim2.new(0.42, 0, 1, 0),
		position = UDim2.new(0, 34, 0, 0),
		textSize = 22,
		align = Enum.TextXAlignment.Left,
		parent = row,
	})
	name.TextTruncate = Enum.TextTruncate.AtEnd
	Build.label({
		name = "Detail",
		text = `{record.quality} · {record.size} cm{variants}`,
		size = UDim2.new(0.3, 0, 1, 0),
		position = UDim2.new(0.42, 34, 0, 0),
		textSize = 18,
		color = Theme.color.inkSoft,
		align = Enum.TextXAlignment.Left,
		parent = row,
	})
	Build.label({
		name = "Value",
		text = `{valueOf(record)} c`,
		size = UDim2.new(0, 70, 1, 0),
		position = UDim2.new(1, -86, 0, 0),
		anchor = Vector2.new(1, 0),
		textSize = 20,
		parent = row,
	})
	local keep = Build.button({
		name = "Keep",
		text = if record.kept then "kept" else "keep",
		size = UDim2.new(0, 70, 0, 30),
		position = UDim2.new(1, -8, 0.5, 0),
		anchor = Vector2.new(1, 0.5),
		parent = row,
	})
	keep.TextSize = 17
	keep.BackgroundColor3 = if record.kept then Theme.color.moss else Theme.color.paper
	keep.Activated:Connect(function()
		rShop:FireServer("keep", { uid = record.uid, kept = not record.kept })
	end)
end

local function baitButton(bait: Baits.BaitDef, order: number)
	local equipped = DataController.get("equipped") or {}
	local licenses = DataController.get("baitLicenses") or {}
	local stock = DataController.get("bait") or {}
	local owned = bait.licensePrice <= 0 or licenses[bait.id] == true
	if not owned then
		return
	end
	local count = if bait.infinite then "∞" else tostring(stock[bait.id] or 0)
	local b = Build.button({
		name = bait.id,
		text = `{bait.displayName} ({count})`,
		size = UDim2.new(0, 150, 1, 0),
		position = UDim2.new(),
		parent = baitRow,
	})
	b.LayoutOrder = order
	b.TextSize = 17
	local current = (equipped.bait ~= "" and equipped.bait) or Baits.DEFAULT
	if current == bait.id then
		b.BackgroundColor3 = Theme.color.moss
	end
	b.Activated:Connect(function()
		rShop:FireServer("equipBait", bait.id)
	end)
end

local function render()
	dirty = false
	for _, child in list:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	for _, child in baitRow:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	for i, bait in Baits.list do
		baitButton(bait, i)
	end

	local inventory = DataController.get("inventory") or {}
	local total = 0
	local n = #inventory
	for i = n, 1, -1 do -- newest first
		local record = inventory[i]
		total += valueOf(record)
		fishRow(record, n - i + 1)
	end
	summary.Text = if n == 0
		then "Your bag is empty. Go catch something!"
		else `{n} fish · worth {total} coins`
end

function BagController.isOpen(): boolean
	return window ~= nil and window.Visible
end

function BagController.toggle()
	window.Visible = not window.Visible
	if window.Visible and dirty then
		render()
	end
end

function BagController.start()
	rShop = Net.event("ShopRequest")
	local gui = Build.screen("LoxBag", 20)
	local content
	window, content = Build.window({
		name = "Bag",
		title = "Bag",
		size = UDim2.new(0.5, 0, 0.7, 0),
		parent = gui,
	})
	summary = Build.label({
		name = "Summary",
		text = "",
		size = UDim2.new(1, 0, 0, 26),
		textSize = 20,
		color = Theme.color.inkSoft,
		parent = content,
	})
	baitRow = Instance.new("Frame")
	baitRow.Name = "Bait"
	baitRow.BackgroundTransparency = 1
	baitRow.Size = UDim2.new(1, 0, 0, 32)
	baitRow.Position = UDim2.new(0, 0, 0, 32)
	baitRow.Parent = content
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = baitRow
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.new(1, 0, 1, -76)
	holder.Position = UDim2.new(0, 0, 0, 76)
	holder.Parent = content
	list = Build.scrollList(holder)

	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	for _, section in { "inventory", "equipped", "bait", "baitLicenses" } do
		DataController.observe(section, function()
			dirty = true
			if window.Visible then
				render()
			end
		end)
	end

	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.KeyCode == Enum.KeyCode.B or input.KeyCode == Enum.KeyCode.ButtonX then
			BagController.toggle()
		end
	end)
end

return BagController
