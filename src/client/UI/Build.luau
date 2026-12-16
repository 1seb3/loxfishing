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

return Build
