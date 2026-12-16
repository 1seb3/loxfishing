--!strict
-- Visual prototype scene (spec 5.3): grass, trees, rocks, wood, water, a
-- cabin and a campfire, used to develop the look before the real map.
-- Run in Studio's command bar (Edit mode). Rebuilds Workspace.PrototypeScene.
-- Deterministic: same seed, same scene.

local CollectionService = game:GetService("CollectionService")

local rng = Random.new(20261216)
local old = workspace:FindFirstChild("PrototypeScene")
if old then
	old:Destroy()
end
local baseplate = workspace:FindFirstChild("Baseplate")
if baseplate then
	baseplate:Destroy()
end

local scene = Instance.new("Model")
scene.Name = "PrototypeScene"

local C = {
	grass = {
		Color3.fromRGB(118, 140, 82),
		Color3.fromRGB(106, 132, 76),
		Color3.fromRGB(128, 146, 88),
	},
	dirt = Color3.fromRGB(122, 98, 72),
	sand = Color3.fromRGB(196, 180, 140),
	rock = {
		Color3.fromRGB(128, 126, 118),
		Color3.fromRGB(112, 110, 104),
		Color3.fromRGB(140, 136, 126),
	},
	wood = Color3.fromRGB(132, 96, 66),
	woodDark = Color3.fromRGB(96, 70, 50),
	plank = Color3.fromRGB(150, 116, 82),
	roof = Color3.fromRGB(150, 78, 60),
	leaf = { Color3.fromRGB(78, 112, 70), Color3.fromRGB(92, 124, 74), Color3.fromRGB(70, 100, 66) },
	trunk = Color3.fromRGB(104, 78, 58),
	water = Color3.fromRGB(70, 118, 128),
}

local function pick<T>(list: { T }): T
	return list[rng:NextInteger(1, #list)]
end

local function part(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	kind: string?
): BasePart
	local p: BasePart
	if kind == "wedge" then
		p = Instance.new("WedgePart")
	elseif kind == "corner" then
		p = Instance.new("CornerWedgePart")
	else
		local pp = Instance.new("Part")
		if kind == "cyl" then
			pp.Shape = Enum.PartType.Cylinder
		end
		p = pp
	end
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function group(name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = scene
	return m
end

-- Ground: a slab with a pond-shaped gap, built from tiles so colour varies.
local ground = group("Ground")
local POND_CENTER = Vector3.new(0, 0, -30)
local POND_RX, POND_RZ = 34, 26
local TILE = 12
for x = -120, 108, TILE do
	for z = -120, 108, TILE do
		local cx, cz = x + TILE / 2, z + TILE / 2
		local dx = (cx - POND_CENTER.X) / (POND_RX + 4)
		local dz = (cz - POND_CENTER.Z) / (POND_RZ + 4)
		if dx * dx + dz * dz > 1 then
			local h = 4 + rng:NextNumber(-0.25, 0.35)
			part(
				ground,
				"Grass",
				Vector3.new(TILE, h, TILE),
				CFrame.new(cx, h / 2 - 2, cz),
				pick(C.grass),
				Enum.Material.Grass
			)
		end
	end
end
-- Pond basin and banks.
local pond = group("Pond")
part(
	pond,
	"Bed",
	Vector3.new(POND_RX * 2 + 24, 2, POND_RZ * 2 + 24),
	CFrame.new(POND_CENTER + Vector3.new(0, -4, 0)),
	C.dirt,
	Enum.Material.Mud
)
for i = 0, 35 do
	local a = i / 36 * math.pi * 2
	local r = 1 + rng:NextNumber(-0.04, 0.06)
	local pos = POND_CENTER + Vector3.new(math.cos(a) * POND_RX * r, -1, math.sin(a) * POND_RZ * r)
	part(
		pond,
		"Bank",
		Vector3.new(10, 3.2, 7),
		CFrame.new(pos)
			* CFrame.Angles(0, -a + math.pi / 2, 0)
			* CFrame.Angles(math.rad(rng:NextNumber(-8, 8)), 0, 0),
		if i % 3 == 0 then C.sand else C.dirt,
		Enum.Material.Sand
	)
end
local water = part(
	pond,
	"Water",
	Vector3.new(POND_RX * 2 + 6, 3, POND_RZ * 2 + 6),
	CFrame.new(POND_CENTER + Vector3.new(0, -1.3, 0)),
	C.water,
	Enum.Material.Glass
)
water.Transparency = 0.25
water.CanCollide = false
water.CastShadow = false
water:SetAttribute("ZoneId", "pond")
CollectionService:AddTag(water, "FishingZone")
-- Lily pads.
for _ = 1, 14 do
	local a = rng:NextNumber(0, math.pi * 2)
	local r = rng:NextNumber(0.35, 0.85)
	local pos = POND_CENTER
		+ Vector3.new(math.cos(a) * POND_RX * r, 0.25, math.sin(a) * POND_RZ * r)
	local pad = part(
		pond,
		"LilyPad",
		Vector3.new(0.15, 2.4, 2.4),
		CFrame.new(pos) * CFrame.Angles(0, rng:NextNumber(0, 6), math.rad(90)),
		Color3.fromRGB(92, 132, 76),
		Enum.Material.SmoothPlastic,
		"cyl"
	)
	pad.CanCollide = false
end

-- Dock into the pond.
local dock = group("Dock")
local dockStart = POND_CENTER + Vector3.new(0, 0.8, POND_RZ + 6)
for i = 0, 9 do
	local z = dockStart.Z - i * 2.1
	part(
		dock,
		"Plank",
		Vector3.new(7, 0.5, 2),
		CFrame.new(dockStart.X, dockStart.Y, z)
			* CFrame.Angles(0, math.rad(rng:NextNumber(-1.5, 1.5)), 0),
		if i % 2 == 0 then C.plank else C.wood,
		Enum.Material.WoodPlanks
	)
end
for _, side in { -3.2, 3.2 } do
	for i = 0, 2 do
		local z = dockStart.Z - i * 9
		part(
			dock,
			"Post",
			Vector3.new(0.8, 5, 0.8),
			CFrame.new(dockStart.X + side, dockStart.Y - 1.4, z),
			C.woodDark,
			Enum.Material.Wood
		)
	end
end
-- Lantern at the dock end.
local lantern = part(
	dock,
	"Lantern",
	Vector3.new(0.8, 1, 0.8),
	CFrame.new(dockStart.X + 3.2, dockStart.Y + 1.8, dockStart.Z - 18),
	Color3.fromRGB(255, 210, 140),
	Enum.Material.Neon
)
local light = Instance.new("PointLight")
light.Color = Color3.fromRGB(255, 196, 130)
light.Range = 18
light.Brightness = 1.2
light.Shadows = true
light.Parent = lantern

-- Cabin.
local cabin = group("Cabin")
local base = CFrame.new(38, 0, 32) * CFrame.Angles(0, math.rad(-20), 0)
part(
	cabin,
	"Floor",
	Vector3.new(18, 1, 14),
	base * CFrame.new(0, 0.5, 0),
	C.woodDark,
	Enum.Material.WoodPlanks
)
local wallH = 8
part(
	cabin,
	"WallBack",
	Vector3.new(18, wallH, 1),
	base * CFrame.new(0, 1 + wallH / 2, 6.5),
	C.wood,
	Enum.Material.Wood
)
part(
	cabin,
	"WallL",
	Vector3.new(1, wallH, 14),
	base * CFrame.new(-8.5, 1 + wallH / 2, 0),
	C.wood,
	Enum.Material.Wood
)
part(
	cabin,
	"WallR",
	Vector3.new(1, wallH, 14),
	base * CFrame.new(8.5, 1 + wallH / 2, 0),
	C.wood,
	Enum.Material.Wood
)
part(
	cabin,
	"WallFrontL",
	Vector3.new(6.5, wallH, 1),
	base * CFrame.new(-5.75, 1 + wallH / 2, -6.5),
	C.wood,
	Enum.Material.Wood
)
part(
	cabin,
	"WallFrontR",
	Vector3.new(6.5, wallH, 1),
	base * CFrame.new(5.75, 1 + wallH / 2, -6.5),
	C.wood,
	Enum.Material.Wood
)
part(
	cabin,
	"Lintel",
	Vector3.new(5, 2, 1),
	base * CFrame.new(0, 1 + wallH - 1, -6.5),
	C.wood,
	Enum.Material.Wood
)
part(
	cabin,
	"Window",
	Vector3.new(0.3, 2.4, 3),
	base * CFrame.new(-8.9, 5.5, 0),
	Color3.fromRGB(255, 214, 150),
	Enum.Material.Neon
)
-- Pitched roof from two wedges.
part(
	cabin,
	"RoofL",
	Vector3.new(20, 5, 9),
	base * CFrame.new(0, 1 + wallH + 2.5, -4.5) * CFrame.Angles(0, math.rad(180), 0),
	C.roof,
	Enum.Material.Slate,
	"wedge"
)
part(
	cabin,
	"RoofR",
	Vector3.new(20, 5, 9),
	base * CFrame.new(0, 1 + wallH + 2.5, 4.5),
	C.roof,
	Enum.Material.Slate,
	"wedge"
)
part(
	cabin,
	"Chimney",
	Vector3.new(2.4, 7, 2.4),
	base * CFrame.new(5, 1 + wallH + 3, 3),
	pick(C.rock),
	Enum.Material.Cobblestone
)
local inside = part(
	cabin,
	"InsideLight",
	Vector3.new(1, 1, 1),
	base * CFrame.new(0, 6, 0),
	Color3.new(),
	Enum.Material.SmoothPlastic
)
inside.Transparency = 1
inside.CanCollide = false
local il = Instance.new("PointLight")
il.Color = Color3.fromRGB(255, 190, 120)
il.Range = 16
il.Brightness = 1
il.Parent = inside

-- Campfire with log seats.
local camp = group("Campfire")
local fireAt = Vector3.new(14, 0.2, 18)
for i = 0, 7 do
	local a = i / 8 * math.pi * 2
	part(
		camp,
		"Stone",
		Vector3.new(1.4, 0.9, 1.1),
		CFrame.new(fireAt + Vector3.new(math.cos(a) * 2.2, 0.3, math.sin(a) * 2.2))
			* CFrame.Angles(0, -a, math.rad(rng:NextNumber(-10, 10))),
		pick(C.rock),
		Enum.Material.Slate
	)
end
for i = 0, 2 do
	local a = i / 3 * math.pi * 2
	part(
		camp,
		"Log",
		Vector3.new(3, 0.6, 0.6),
		CFrame.new(fireAt + Vector3.new(0, 0.6, 0)) * CFrame.Angles(0, a, math.rad(25)),
		C.woodDark,
		Enum.Material.Wood
	)
end
local ember = part(
	camp,
	"Embers",
	Vector3.new(1.6, 0.4, 1.6),
	CFrame.new(fireAt + Vector3.new(0, 0.3, 0)),
	Color3.fromRGB(255, 120, 60),
	Enum.Material.Neon
)
ember.CanCollide = false
local fire = Instance.new("Fire")
fire.Size = 4
fire.Heat = 6
fire.Color = Color3.fromRGB(255, 150, 70)
fire.SecondaryColor = Color3.fromRGB(255, 220, 120)
fire.Parent = ember
local fl = Instance.new("PointLight")
fl.Color = Color3.fromRGB(255, 160, 90)
fl.Range = 22
fl.Brightness = 1.6
fl.Shadows = true
fl.Parent = ember
for i = 0, 2 do
	local a = i / 3 * math.pi * 2 + 0.5
	part(
		camp,
		"Seat",
		Vector3.new(5, 1.4, 1.4),
		CFrame.new(fireAt + Vector3.new(math.cos(a) * 6.5, 0.7, math.sin(a) * 6.5))
			* CFrame.Angles(0, -a + math.pi / 2, 0),
		C.wood,
		Enum.Material.Wood,
		"cyl"
	)
end

-- Trees: trunk + stacked, rotated canopy blocks for a faceted look.
local trees = group("Trees")
local function tree(at: Vector3, scale: number)
	local m = Instance.new("Model")
	m.Name = "Tree"
	local h = 9 * scale
	part(
		m,
		"Trunk",
		Vector3.new(1.6 * scale, h, 1.6 * scale),
		CFrame.new(at + Vector3.new(0, h / 2, 0))
			* CFrame.Angles(0, rng:NextNumber(0, 6), math.rad(rng:NextNumber(-3, 3))),
		C.trunk,
		Enum.Material.Wood
	)
	local layers = rng:NextInteger(2, 3)
	for i = 1, layers do
		local s = (8.5 - i * 2) * scale
		part(
			m,
			"Leaves",
			Vector3.new(s, s * 0.75, s),
			CFrame.new(at + Vector3.new(0, h + (i - 1) * 3.2 * scale, 0))
				* CFrame.Angles(
					math.rad(rng:NextNumber(-12, 12)),
					rng:NextNumber(0, 6),
					math.rad(rng:NextNumber(-12, 12))
				),
			pick(C.leaf),
			Enum.Material.Grass
		)
	end
	m.Parent = trees
end
local placed = 0
while placed < 26 do
	local p = Vector3.new(rng:NextNumber(-110, 110), 2, rng:NextNumber(-110, 110))
	local d = Vector3.new(
		(p.X - POND_CENTER.X) / (POND_RX + 12),
		0,
		(p.Z - POND_CENTER.Z) / (POND_RZ + 12)
	)
	local nearCabin = (p - Vector3.new(38, 2, 32)).Magnitude < 18
	local nearFire = (p - Vector3.new(14, 2, 18)).Magnitude < 14
	local nearSpawn = (p - Vector3.new(10, 2, 46)).Magnitude < 12
	if d.Magnitude > 1 and not nearCabin and not nearFire and not nearSpawn then
		tree(p, rng:NextNumber(0.8, 1.35))
		placed += 1
	end
end

-- Rocks.
local rocks = group("Rocks")
for _ = 1, 22 do
	local a = rng:NextNumber(0, math.pi * 2)
	local nearPond = rng:NextNumber() < 0.5
	local p = if nearPond
		then POND_CENTER + Vector3.new(math.cos(a) * (POND_RX + 3), 1, math.sin(a) * (POND_RZ + 3))
		else Vector3.new(rng:NextNumber(-110, 110), 2, rng:NextNumber(-110, 110))
	local s = rng:NextNumber(1.5, 4.5)
	part(
		rocks,
		"Rock",
		Vector3.new(s * 1.3, s, s),
		CFrame.new(p)
			* CFrame.Angles(rng:NextNumber(0, 1), rng:NextNumber(0, 6), rng:NextNumber(0, 1)),
		pick(C.rock),
		Enum.Material.Slate
	)
end

-- Grass tufts: small faceted wedges, no collision.
local tufts = group("Tufts")
for _ = 1, 140 do
	local p = Vector3.new(rng:NextNumber(-110, 110), 2.4, rng:NextNumber(-110, 110))
	local d =
		Vector3.new((p.X - POND_CENTER.X) / (POND_RX + 4), 0, (p.Z - POND_CENTER.Z) / (POND_RZ + 4))
	if d.Magnitude > 1 then
		local t = part(
			tufts,
			"Tuft",
			Vector3.new(0.3, rng:NextNumber(0.8, 1.6), 0.9),
			CFrame.new(p) * CFrame.Angles(0, rng:NextNumber(0, 6), 0),
			pick(C.grass):Lerp(Color3.fromRGB(170, 170, 100), 0.2),
			Enum.Material.Grass,
			"wedge"
		)
		t.CanCollide = false
		t.CastShadow = false
	end
end

-- Invisible boundary walls so players stay in the test area.
local walls = group("Bounds")
for _, w in { { 0, -121, 244, 1 }, { 0, 121, 244, 1 }, { -121, 0, 1, 244 }, { 121, 0, 1, 244 } } do
	local b = part(
		walls,
		"Wall",
		Vector3.new(w[3], 40, w[4]),
		CFrame.new(w[1], 20, w[2]),
		Color3.new(),
		Enum.Material.SmoothPlastic
	)
	b.Transparency = 1
end

scene.Parent = workspace

local spawn = workspace:FindFirstChildOfClass("SpawnLocation")
if spawn then
	spawn.CFrame = CFrame.new(10, 2.6, 46)
	spawn.Transparency = 1
	spawn.CanCollide = false
	local decal = spawn:FindFirstChildOfClass("Decal")
	if decal then
		decal:Destroy()
	end
end

return `built PrototypeScene with {#scene:GetDescendants()} instances`
