--!strict
-- LoxFishing's visual language for every interface: warm paper panels, soft
-- ink, rounded hand-drawn feel. All screens pull colours and fonts from here.

local Theme = {}

Theme.color = {
	paper = Color3.fromRGB(241, 231, 207),
	paperDark = Color3.fromRGB(222, 206, 172),
	ink = Color3.fromRGB(62, 50, 42),
	inkSoft = Color3.fromRGB(120, 104, 88),
	moss = Color3.fromRGB(104, 138, 92),
	rust = Color3.fromRGB(196, 104, 76),
	water = Color3.fromRGB(86, 132, 150),
	shadow = Color3.fromRGB(30, 24, 20),
}

Theme.quality = {
	Normal = Color3.fromRGB(150, 140, 128),
	Bronze = Color3.fromRGB(176, 112, 64),
	Silver = Color3.fromRGB(150, 164, 176),
	Gold = Color3.fromRGB(214, 168, 56),
	Diamond = Color3.fromRGB(92, 190, 206),
	Primordial = Color3.fromRGB(150, 92, 176),
} :: { [string]: Color3 }

Theme.variant = {
	Abyssal = Color3.fromRGB(40, 52, 110),
} :: { [string]: Color3 }

Theme.font = {
	body = Font.fromEnum(Enum.Font.PatrickHand),
	heading = Font.fromEnum(Enum.Font.FredokaOne),
}

Theme.radius = UDim.new(0, 10)

return Theme
