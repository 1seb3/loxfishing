--!strict
-- Tiny helpers for building themed UI in code. Every screen uses these so the
-- look stays consistent.

local Theme = require(script.Parent.Theme)

local Build = {}

function Build.screen(name: string, order: number?): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = order or 0
	return gui
end

function Build.corner(parent: GuiObject, radius: UDim?)
	local c = Instance.new("UICorner")
	c.CornerRadius = radius or Theme.radius
	c.Parent = parent
end

function Build.stroke(parent: GuiObject, color: Color3?, thickness: number?)
	local s = Instance.new("UIStroke")
	s.Color = color or Theme.color.ink
	s.Thickness = thickness or 2
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
end

function Build.padding(parent: GuiObject, px: number)
	local p = Instance.new("UIPadding")
	local u = UDim.new(0, px)
	p.PaddingTop, p.PaddingBottom, p.PaddingLeft, p.PaddingRight = u, u, u, u
	p.Parent = parent
end

function Build.panel(props: {
	name: string,
	size: UDim2,
	position: UDim2,
	anchor: Vector2?,
	parent: Instance?,
}): Frame
	local f = Instance.new("Frame")
	f.Name = props.name
	f.Size = props.size
	f.Position = props.position
	f.AnchorPoint = props.anchor or Vector2.zero
	f.BackgroundColor3 = Theme.color.paper
	f.BorderSizePixel = 0
	Build.corner(f)
	Build.stroke(f, Theme.color.ink, 2)
	f.Parent = props.parent
	return f
end

function Build.label(props: {
	name: string,
	text: string,
	size: UDim2,
	position: UDim2?,
	anchor: Vector2?,
	textSize: number?,
	heading: boolean?,
	color: Color3?,
	align: Enum.TextXAlignment?,
	parent: Instance?,
}): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = props.name
	l.Text = props.text
	l.Size = props.size
	l.Position = props.position or UDim2.new()
	l.AnchorPoint = props.anchor or Vector2.zero
	l.BackgroundTransparency = 1
	l.FontFace = if props.heading then Theme.font.heading else Theme.font.body
	l.TextSize = props.textSize or 22
	l.TextColor3 = props.color or Theme.color.ink
	l.TextXAlignment = props.align or Enum.TextXAlignment.Center
	l.TextWrapped = true
	l.Parent = props.parent
	return l
end

function Build.button(props: {
	name: string,
	text: string,
	size: UDim2,
	position: UDim2,
	anchor: Vector2?,
	parent: Instance?,
}): TextButton
	local b = Instance.new("TextButton")
	b.Name = props.name
	b.Text = props.text
	b.Size = props.size
	b.Position = props.position
	b.AnchorPoint = props.anchor or Vector2.zero
	b.BackgroundColor3 = Theme.color.paper
	b.AutoButtonColor = true
	b.FontFace = Theme.font.heading
	b.TextSize = 22
	b.TextColor3 = Theme.color.ink
	b.BorderSizePixel = 0
	Build.corner(b, UDim.new(1, 0))
	Build.stroke(b, Theme.color.ink, 2)
	b.Parent = props.parent
	return b
end

-- A centred paper window with a title and a close button. Returns the window
-- and its content frame. Starts hidden; use Build.setOpen to show or hide.
function Build.window(props: {
	name: string,
	title: string,
	size: UDim2,
	parent: Instance?,
}): (Frame, Frame, TextButton)
	local w = Build.panel({
		name = props.name,
		size = props.size,
		position = UDim2.fromScale(0.5, 0.5),
		anchor = Vector2.new(0.5, 0.5),
		parent = props.parent,
	})
	w.Visible = false
	local limit = Instance.new("UISizeConstraint")
	limit.MinSize = Vector2.new(280, 220)
	limit.Parent = w
	Build.label({
		name = "Title",
		text = props.title,
		size = UDim2.new(1, -100, 0, 40),
		position = UDim2.new(0.5, 0, 0, 10),
		anchor = Vector2.new(0.5, 0),
		textSize = 30,
		heading = true,
		parent = w,
	})
	local close = Build.button({
		name = "Close",
		text = "x",
		size = UDim2.new(0, 36, 0, 36),
		position = UDim2.new(1, -12, 0, 12),
		anchor = Vector2.new(1, 0),
		parent = w,
	})
	local content = Instance.new("Frame")
	content.Name = "Content"
	content.BackgroundTransparency = 1
	content.Size = UDim2.new(1, -32, 1, -72)
	content.Position = UDim2.new(0, 16, 0, 58)
	content.Parent = w
	close.Activated:Connect(function()
		w.Visible = false
	end)
	return w, content, close
end

-- A vertical scrolling list that grows with its rows.
function Build.scrollList(parent: Instance, gap: number?): ScrollingFrame
	local list = Instance.new("ScrollingFrame")
	list.Name = "List"
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.Size = UDim2.fromScale(1, 1)
	list.CanvasSize = UDim2.new()
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.ScrollingDirection = Enum.ScrollingDirection.Y
	list.ScrollBarThickness = 6
	list.ScrollBarImageColor3 = Theme.color.inkSoft
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, gap or 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list
	list.Parent = parent
	return list
end

-- A plain row frame for lists.
function Build.row(parent: Instance, height: number, order: number): Frame
	local r = Instance.new("Frame")
	r.Name = `Row{order}`
	r.LayoutOrder = order
	r.Size = UDim2.new(1, -8, 0, height)
	r.BackgroundColor3 = Theme.color.paperDark
	r.BorderSizePixel = 0
	Build.corner(r, UDim.new(0, 8))
	r.Parent = parent
	return r
end

return Build
