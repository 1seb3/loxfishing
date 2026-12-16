--!strict
-- Builds the LoxFishing island in Studio (Edit mode) from IslandData, which
-- tools/map/export_luau.py generates from layout.json. Put IslandData in
-- ServerStorage, then run this from the command bar or an MCP call.
-- Rebuilds Workspace.Island from scratch. Deterministic.
--
-- Look: flat-shaded low-poly, olive grass tops, rust cliffs with a hanging
-- grass lip, teal sea with a cream foam line, autumn blob trees.

local CollectionService = game:GetService("CollectionService")
local ServerStorage = game:GetService("ServerStorage")

local D = require(ServerStorage:WaitForChild("IslandData")) :: any
local rng = Random.new(20261216)

local SEA_FLOOR = -4
local WALL_BOTTOM = -6

local C = {
	grass = {
		low = Color3.fromRGB(122, 124, 46),
		mid = Color3.fromRGB(112, 116, 42),
		high = Color3.fromRGB(100, 108, 38),
	} :: { [string]: Color3 },
	lip = {
		low = Color3.fromRGB(92, 96, 32),
		mid = Color3.fromRGB(84, 90, 30),
		high = Color3.fromRGB(76, 84, 28),
	} :: { [string]: Color3 },
	cliff = {
		Color3.fromRGB(132, 62, 42),
		Color3.fromRGB(124, 58, 40),
		Color3.fromRGB(140, 68, 46),
	},
	sand = Color3.fromRGB(222, 180, 118),
	sandWall = Color3.fromRGB(196, 150, 96),
	sea = Color3.fromRGB(30, 112, 108),
	seaFloor = Color3.fromRGB(38, 104, 100),
	water = Color3.fromRGB(32, 116, 112),
	foam = Color3.fromRGB(242, 232, 206),
	path = Color3.fromRGB(176, 136, 88),
	wood = Color3.fromRGB(118, 76, 50),
	woodDark = Color3.fromRGB(92, 58, 40),
	plank = Color3.fromRGB(150, 104, 66),
	trunk = Color3.fromRGB(112, 74, 52),
	leaves = {
		Color3.fromRGB(214, 140, 76),
		Color3.fromRGB(202, 160, 100),
		Color3.fromRGB(176, 170, 78),
		Color3.fromRGB(150, 156, 66),
		Color3.fromRGB(222, 166, 96),
	},
	bush = {
		Color3.fromRGB(150, 156, 62),
		Color3.fromRGB(170, 160, 74),
		Color3.fromRGB(132, 142, 56),
	},
	rock = {
		Color3.fromRGB(150, 126, 104),
		Color3.fromRGB(134, 112, 94),
		Color3.fromRGB(162, 138, 112),
	},
	awningA = Color3.fromRGB(196, 72, 56),
	awningB = Color3.fromRGB(242, 232, 206),
	ink = Color3.fromRGB(62, 50, 42),
}

local old = workspace:FindFirstChild("Island")
if old then
	old:Destroy()
end
for _, name in { "PrototypeScene", "Baseplate" } do
	local o = workspace:FindFirstChild(name)
	if o then
		o:Destroy()
	end
end

local island = Instance.new("Model")
island.Name = "Island"
local groups: { [string]: Model } = {}
local function group(name: string): Model
	local g = groups[name]
	if not g then
		g = Instance.new("Model")
		g.Name = name
		g.Parent = island
		groups[name] = g
	end
	return g
end

local made = 0
local function tick()
	made += 1
	if made % 400 == 0 then
		task.wait()
	end
end

local function style(p: BasePart, color: Color3, material: Enum.Material?)
	p.Anchored = true
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CastShadow = true
end

local function part(
	parent: Instance,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	kind: string?
): BasePart
	local p: BasePart
	if kind == "wedge" then
		p = Instance.new("WedgePart")
	elseif kind == "ball" then
		local b = Instance.new("Part")
		b.Shape = Enum.PartType.Ball
		p = b
	elseif kind == "cyl" then
		local b = Instance.new("Part")
		b.Shape = Enum.PartType.Cylinder
		p = b
	else
		p = Instance.new("Part")
	end
	p.Size = size
	p.CFrame = cf
	style(p, color)
	p.Parent = parent
	tick()
	return p
end

-- Flat triangle as two wedges; top face exactly at the given points.
local function tri(
	parent: Instance,
	a: Vector3,
	b: Vector3,
	c: Vector3,
	color: Color3,
	thick: number
): { BasePart }
	local down = Vector3.new(0, -thick / 2, 0)
	a, b, c = a + down, b + down, c + down
	local ab, ac, bc = b - a, c - a, c - b
	local abd, acd, bcd = ab:Dot(ab), ac:Dot(ac), bc:Dot(bc)
	if abd > acd and abd > bcd then
		c, a = a, c
	elseif acd > bcd and acd > abd then
		a, b = b, a
	end
	ab, ac, bc = b - a, c - a, c - b
	if ac:Cross(ab).Magnitude < 1e-3 then
		return {}
	end
	local right = ac:Cross(ab).Unit
	local up = bc:Cross(right).Unit
	local back = bc.Unit
	local height = math.abs(ab:Dot(up))
	local out = {}
	local d1 = math.abs(ab:Dot(back))
	local d2 = math.abs(ac:Dot(back))
	if height > 0.05 and d1 > 0.05 then
		table.insert(
			out,
			part(
				parent,
				Vector3.new(thick, height, d1),
				CFrame.fromMatrix((a + b) / 2, right, up, back),
				color,
				"wedge"
			)
		)
	end
	if height > 0.05 and d2 > 0.05 then
		table.insert(
			out,
			part(
				parent,
				Vector3.new(thick, height, d2),
				CFrame.fromMatrix((a + c) / 2, -right, up, -back),
				color,
				"wedge"
			)
		)
	end
	return out
end

local function v3(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

-- 1. Sea, sea floor and bounds --------------------------------------------
do
	local sea = group("Sea")
	for ix = -1, 0 do
		for iz = -1, 0 do
			local cx, cz = ix * 1400 + 700, iz * 1400 + 700
			local w = part(sea, v3(1400, 2, 1400), CFrame.new(cx, -1, cz), C.sea)
			w.Name = "SeaWater"
			w.CanCollide = false
			w.CastShadow = false
			w.Transparency = 0
			w:SetAttribute("ZoneId", "ocean")
			CollectionService:AddTag(w, "FishingZone")
			local f = part(sea, v3(1400, 2, 1400), CFrame.new(cx, SEA_FLOOR - 1, cz), C.seaFloor)
			f.Name = "SeaFloor"
			f.CastShadow = false
		end
	end
	-- Invisible bounds a little way offshore.
	local R = 560
	for _, spec in
		{
			{ v3(0, 20, -R), v3(2 * R, 60, 4) },
			{ v3(0, 20, R), v3(2 * R, 60, 4) },
			{ v3(-R, 20, 0), v3(4, 60, 2 * R) },
			{ v3(R, 20, 0), v3(4, 60, 2 * R) },
		}
	do
		local b = part(sea, spec[2], CFrame.new(spec[1]), C.sea)
		b.Name = "Bound"
		b.Transparency = 1
		b.CanQuery = false
		b.CastShadow = false
	end
end

-- 2. Walkable tops ------------------------------------------------------------
for _, top in D.tops do
	local g = group("Ground_" .. top.tier)
	local color = if top.mat == "sand" then C.sand else C.grass[top.tier]
	for _, t in top.tris do
		local h = top.h
		for _, w in tri(g, v3(t[1], h, t[2]), v3(t[3], h, t[4]), v3(t[5], h, t[6]), color, 2) do
			w.Name = "Top"
		end
	end
end

-- 3. Cliffs with the hanging grass lip ---------------------------------------
for _, wall in D.walls do
	local g = group("Cliffs_" .. wall.tier)
	local sandy = wall.mat == "sand"
	local h = wall.h
	for _, ring in wall.rings do
		local n = #ring
		for i = 1, n do
			local p1, p2 = ring[i], ring[i % n + 1]
			local a, b = v3(p1[1], 0, p1[2]), v3(p2[1], 0, p2[2])
			local len = (b - a).Magnitude
			if len < 0.5 then
				continue
			end
			local dir = (b - a).Unit
			local out = v3(dir.Z, 0, -dir.X) -- land is on the left
			local mid = (a + b) / 2
			local height = h - WALL_BOTTOM
			local cf = CFrame.fromMatrix(
				v3(mid.X, WALL_BOTTOM + height / 2 - 0.05, mid.Z),
				dir,
				Vector3.yAxis
			)
			local wp = part(
				g,
				v3(len + 1.2, height - 0.1, 2.4),
				cf,
				if sandy then C.sandWall else C.cliff[rng:NextInteger(1, #C.cliff)]
			)
			wp.Name = "Cliff"
			if sandy or h < 4 then
				continue
			end
			-- Lip: sawtooth grass teeth hanging over the cliff face.
			local s = 0
			while s < len do
				local w = rng:NextNumber(2.2, 3.6)
				local toothLen = math.min(w, len - s)
				if toothLen < 0.8 then
					break
				end
				local drop = rng:NextNumber(1.8, math.min(4.2, (h - SEA_FLOOR) * 0.5))
				local centre = a + dir * (s + toothLen / 2) + out * 1.3
				local tcf = CFrame.fromMatrix(
					v3(centre.X, h - drop / 2 + 0.02, centre.Z),
					out,
					-Vector3.yAxis
				)
				local tooth = part(g, v3(0.5, drop, toothLen), tcf, C.lip[wall.tier], "wedge")
				tooth.Name = "Lip"
				tooth.CastShadow = false
				tooth.CanCollide = false
				tooth.CanQuery = false
				s += toothLen
			end
			-- Grass rim cap so the top edge reads as a soft lip.
			local rim = part(
				g,
				v3(len + 0.6, 0.5, 1.4),
				CFrame.fromMatrix(v3(mid.X, h + 0.05, mid.Z) + out * 0.9, dir, Vector3.yAxis),
				C.lip[wall.tier]
			)
			rim.Name = "Rim"
			rim.CanCollide = false
			rim.CastShadow = false
		end
	end
end

-- 4. Inland water --------------------------------------------------------------
for _, water in D.waters do
	local g = group("Water_" .. water.zone)
	for _, t in water.tris do
		local L = water.level
		for _, w in tri(g, v3(t[1], L, t[2]), v3(t[3], L, t[4]), v3(t[5], L, t[6]), C.water, 1) do
			w.Name = "Water"
			w.CanCollide = false
			w.CastShadow = false
			w.Transparency = 0
			w:SetAttribute("ZoneId", water.zone)
			CollectionService:AddTag(w, "FishingZone")
		end
	end
	-- Bed so you can wade in the shallows.
	for _, t in water.tris do
		local B = water.level - 4
		for _, w in tri(g, v3(t[1], B, t[2]), v3(t[3], B, t[4]), v3(t[5], B, t[6]), C.seaFloor, 1) do
			w.Name = "Bed"
			w.CastShadow = false
		end
	end
	-- Foam edge.
	for _, ring in water.rings do
		local n = #ring
		for i = 1, n do
			local p1, p2 = ring[i], ring[i % n + 1]
			local a, b = v3(p1[1], water.level + 0.06, p1[2]), v3(p2[1], water.level + 0.06, p2[2])
			local len = (b - a).Magnitude
			if len < 0.5 then
				continue
			end
			local f = part(
				g,
				v3(len + 0.8, 0.12, 1.6),
				CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.rad(90), 0),
				C.foam
			)
			f.Name = "Foam"
			f.CanCollide = false
			f.CanQuery = false
			f.CastShadow = false
		end
	end
end

-- 5. Coast foam line -----------------------------------------------------------
do
	local g = group("Foam")
	for _, ring in D.coast do
		local n = #ring
		for i = 1, n do
			local p1, p2 = ring[i], ring[i % n + 1]
			local a, b = v3(p1[1], 0.06, p1[2]), v3(p2[1], 0.06, p2[2])
			local len = (b - a).Magnitude
			if len < 0.5 then
				continue
			end
			local dir = (b - a).Unit
			local out = v3(dir.Z, 0, -dir.X)
			local f = part(
				g,
				v3(len + 1, 0.12, 2.4),
				CFrame.fromMatrix((a + b) / 2 + out * 1.4, dir, Vector3.yAxis),
				C.foam
			)
			f.Name = "Foam"
			f.CanCollide = false
			f.CanQuery = false
			f.CastShadow = false
		end
	end
end

task.wait()
island.Parent = workspace -- parent now so ground raycasts work for props

-- Ground lookup for props (ignores water and decoration).
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Include
local groundList = {}
for name, g in groups do
	if name:sub(1, 7) == "Ground_" or name:sub(1, 7) == "Cliffs_" then
		table.insert(groundList, g)
	end
end
groundParams.FilterDescendantsInstances = groundList
local function groundAt(x: number, z: number): (number?, Instance?)
	local hit = workspace:Raycast(v3(x, 200, z), v3(0, -260, 0), groundParams)
	if hit and hit.Instance.Name == "Top" then
		return hit.Position.Y, hit.Instance
	end
	return nil, nil
end

-- 6. Ramps ---------------------------------------------------------------------
local HEIGHTS: { [string]: number } = {}
for _, top in D.tops do
	HEIGHTS[top.tier] = top.h
end
do
	local g = group("Ramps")
	for _, r in D.ramps do
		local x, z, deg, w, from, to = r[1], r[2], r[3], r[4], r[5], r[6]
		local hf, ht = HEIGHTS[from], HEIGHTS[to]
		local dir = v3(math.sin(math.rad(deg)), 0, -math.cos(math.rad(deg)))
		local dh = math.abs(hf - ht)
		local L = dh * 2.6
		local lowY, highY = math.min(hf, ht), math.max(hf, ht)
		local towardHigh = if ht > hf then dir else -dir
		local centre = v3(x, (lowY + highY) / 2 - 0.05, z)
		local cf = CFrame.lookAt(centre, centre - towardHigh)
		local ramp = part(g, v3(w, dh, L), cf, C.path, "wedge")
		ramp.Name = "Ramp"
		-- Little side rails.
		for _, side in { -1, 1 } do
			local railPos = centre + cf.RightVector * side * (w / 2 + 0.4)
			local rail = part(
				g,
				v3(0.6, 1.2, L),
				CFrame.lookAt(railPos, railPos - towardHigh)
					* CFrame.Angles(math.atan2(dh, L), 0, 0),
				C.woodDark
			)
			rail.Name = "Rail"
			rail.CanCollide = false
		end
	end
end

-- 7. Bridges and piers -----------------------------------------------------------
do
	local g = group("Wood")
	for _, br in D.bridges do
		local a, b, w = br[1], br[2], br[3]
		local ya = groundAt(a[1], a[2]) or 8
		local yb = groundAt(b[1], b[2]) or 8
		local y = math.max(ya, yb) + 0.4
		local pa, pb = v3(a[1], y, a[2]), v3(b[1], y, b[2])
		local len = (pb - pa).Magnitude + 6
		local cf = CFrame.lookAt((pa + pb) / 2, pb)
		local planks = math.floor(len / 1.6)
		for i = 0, planks - 1 do
			local off = -len / 2 + (i + 0.5) * (len / planks)
			local pl = part(
				g,
				v3(w, 0.6, len / planks - 0.25),
				cf * CFrame.new(0, 0, off),
				if i % 2 == 0 then C.plank else C.wood
			)
			pl.Name = "Plank"
		end
		for _, side in { -1, 1 } do
			part(g, v3(0.5, 0.5, len), cf * CFrame.new(side * (w / 2 - 0.3), 2.6, 0), C.woodDark).Name =
				"Rail"
			for k = -1, 1 do
				part(
					g,
					v3(0.6, 2.8, 0.6),
					cf * CFrame.new(side * (w / 2 - 0.3), 1.3, k * (len / 2 - 0.5)),
					C.woodDark
				).Name =
					"Post"
			end
		end
	end
	for _, pier in D.piers do
		local line, w = pier[1], pier[2]
		local y = 3
		for i = 1, #line - 1 do
			local a, b = line[i], line[i + 1]
			local pa, pb = v3(a[1], y, a[2]), v3(b[1], y, b[2])
			local dir = (pb - pa).Unit
			pa -= dir * (w / 2)
			pb += dir * (w / 2)
			local len = (pb - pa).Magnitude
			local cf = CFrame.lookAt((pa + pb) / 2, pb)
			local planks = math.floor(len / 1.6)
			for k = 0, planks - 1 do
				local off = -len / 2 + (k + 0.5) * (len / planks)
				part(
					g,
					v3(w, 0.6, len / planks - 0.2),
					cf * CFrame.new(0, 0, off),
					if k % 3 == 0 then C.wood else C.plank
				).Name =
					"Plank"
			end
			local posts = math.floor(len / 10)
			for k = 0, posts do
				local off = -len / 2 + k * (len / math.max(posts, 1))
				for _, side in { -1, 1 } do
					local tall = rng:NextNumber(1, 2.6)
					local pp = part(
						g,
						v3(1.1, y - SEA_FLOOR + tall, 1.1),
						cf * CFrame.new(side * (w / 2 - 0.2), (SEA_FLOOR - y + tall) / 2, off),
						C.woodDark
					)
					pp.Name = "Post"
				end
			end
		end
	end
end

-- 8. Falls -----------------------------------------------------------------------
do
	local g = group("Falls")
	for _, f in D.falls do
		local top, bottom = 23, 3
		local c = v3(f[1], (top + bottom) / 2, f[2])
		local sheet = part(
			g,
			v3(20, top - bottom, 2),
			CFrame.new(c) * CFrame.Angles(0, math.rad(-25), 0),
			C.water
		)
		sheet.Name = "FallSheet"
		sheet.Transparency = 0.1
		sheet.CanCollide = false
		for k = 0, 5 do
			local streak = part(
				g,
				v3(1.2, top - bottom, 2.2),
				CFrame.new(c)
					* CFrame.Angles(0, math.rad(-25), 0)
					* CFrame.new(-8 + k * 3.2, 0, 0.2),
				C.foam
			)
			streak.Transparency = 0.35
			streak.CanCollide = false
		end
		local splash = part(
			g,
			v3(1, 26, 26),
			CFrame.new(f[1], bottom + 0.1, f[2] + 8) * CFrame.Angles(0, 0, math.rad(90)),
			C.foam,
			"cyl"
		)
		splash.Transparency = 0.25
		splash.CanCollide = false
	end
end

-- 9. Trees, bushes, rocks ------------------------------------------------------------
local function tree(g: Instance, x: number, y: number, z: number)
	local h = rng:NextNumber(14, 24)
	local lean = CFrame.Angles(
		math.rad(rng:NextNumber(-5, 5)),
		rng:NextNumber(0, 6.28),
		math.rad(rng:NextNumber(-5, 5))
	)
	local base = CFrame.new(x, y, z) * lean
	part(g, v3(2.4, h, 2.4), base * CFrame.new(0, h / 2 - 0.5, 0), C.trunk).Name = "Trunk"
	for _, side in { -1, 1 } do
		local bl = rng:NextNumber(5, 8)
		local br = part(
			g,
			v3(1.3, bl, 1.3),
			base
				* CFrame.new(side * 1.6, h * 0.62, 0)
				* CFrame.Angles(0, 0, math.rad(-side * 40))
				* CFrame.new(0, bl / 2, 0),
			C.trunk
		)
		br.Name = "Branch"
	end
	local leaf = C.leaves[rng:NextInteger(1, #C.leaves)]
	local blobs = rng:NextInteger(3, 5)
	for i = 1, blobs do
		local r = rng:NextNumber(8, 13)
		local off = v3(rng:NextNumber(-6, 6), rng:NextNumber(-1.5, 3.5), rng:NextNumber(-6, 6))
		local b = part(g, v3(r, r, r), base * CFrame.new(0, h + 1.5, 0) + off, leaf, "ball")
		b.Name = "Leaves"
		b.CanCollide = false
	end
end

local function bush(g: Instance, x: number, y: number, z: number)
	local color = C.bush[rng:NextInteger(1, #C.bush)]
	for i = 1, rng:NextInteger(2, 4) do
		local r = rng:NextNumber(3, 5.5)
		local b = part(
			g,
			v3(r, r, r),
			CFrame.new(x + rng:NextNumber(-2.5, 2.5), y + r * 0.3, z + rng:NextNumber(-2.5, 2.5)),
			color,
			"ball"
		)
		b.Name = "Bush"
		b.CanCollide = false
	end
end

local function rock(g: Instance, x: number, y: number, z: number, scale: number)
	local color = C.rock[rng:NextInteger(1, #C.rock)]
	for i = 1, rng:NextInteger(1, 3) do
		local s = v3(rng:NextNumber(3, 6), rng:NextNumber(2, 4.5), rng:NextNumber(3, 6)) * scale
		local cf = CFrame.new(
			x + rng:NextNumber(-2, 2) * scale,
			y + s.Y * 0.3,
			z + rng:NextNumber(-2, 2) * scale
		) * CFrame.Angles(
			rng:NextNumber(-0.4, 0.4),
			rng:NextNumber(0, 6.28),
			rng:NextNumber(-0.4, 0.4)
		)
		part(g, s, cf, color).Name = "Rock"
	end
end

do
	local g = group("Trees")
	for _, t in D.trees do
		local y = groundAt(t[1], t[2])
		if y then
			tree(g, t[1], y, t[2])
			if rng:NextNumber() < 0.5 then
				local a = rng:NextNumber(0, 6.28)
				local bx, bz = t[1] + math.cos(a) * 7, t[2] + math.sin(a) * 7
				local by = groundAt(bx, bz)
				if by then
					bush(g, bx, by, bz)
				end
			end
		end
	end
	local r = group("Rocks")
	for _, p in D.rocks do
		rock(r, p[1], SEA_FLOOR, p[2], 2.2)
	end
	-- Scatter small rocks and bushes on land.
	for i = 1, 160 do
		local x, z = rng:NextNumber(-400, 400), rng:NextNumber(-380, 380)
		local y = groundAt(x, z)
		if y then
			if i % 2 == 0 then
				rock(r, x, y, z, 0.5)
			else
				bush(g, x, y, z)
			end
		end
	end
end

-- 10. Hub buildings -------------------------------------------------------------------
local function sign(parent: BasePart, text: string, face: Enum.NormalId, color: Color3)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 1
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextScaled = true
	label.FontFace = Font.fromEnum(Enum.Font.PatrickHand)
	label.TextColor3 = color
	label.Parent = gui
	gui.Parent = parent
end

local function facing(x: number, z: number, tx: number, tz: number): CFrame
	local y = groundAt(x, z) or 16
	return CFrame.lookAt(v3(x, y, z), v3(tx, y, tz))
end

do
	local g = group("Hub")
	local P = D.places
	local centre = P.spawn

	-- Bait & Tackle stall.
	do
		local p = P.bait_shop
		local base = facing(p[1], p[2], centre[1], centre[2])
		part(g, v3(16, 0.8, 10), base * CFrame.new(0, 0.4, 0), C.plank).Name = "Floor"
		local counter = part(g, v3(12, 3.6, 2.4), base * CFrame.new(0, 2.6, -3), C.wood)
		counter.Name = "Counter"
		CollectionService:AddTag(counter, "LoxShop")
		for _, sx in { -7.4, 7.4 } do
			for _, sz in { -4.4, 4.4 } do
				part(g, v3(0.9, 11, 0.9), base * CFrame.new(sx, 6, sz), C.woodDark).Name = "Post"
			end
		end
		part(g, v3(16, 0.6, 2), base * CFrame.new(0, 11.4, -4.6), C.woodDark).Name = "SignBoard"
		local board = part(g, v3(10, 2.6, 0.4), base * CFrame.new(0, 13, -4.9), C.plank)
		board.Name = "Sign"
		sign(board, "BAIT & TACKLE", Enum.NormalId.Front, C.awningA)
		for i = 0, 7 do
			local stripe = part(
				g,
				v3(2, 0.4, 11.5),
				base * CFrame.new(-7 + i * 2, 11.7, 0) * CFrame.Angles(math.rad(-12), 0, 0),
				if i % 2 == 0 then C.awningA else C.awningB
			)
			stripe.Name = "Awning"
		end
		part(g, v3(3, 3, 3), base * CFrame.new(5, 2.3, 2), C.wood).Name = "Crate"
		part(
			g,
			v3(2.4, 2.4, 2.4),
			base * CFrame.new(5.4, 5, 2.2) * CFrame.Angles(0, 0.4, 0),
			C.plank
		).Name =
			"Crate"
	end

	-- General store shack (doors open later).
	do
		local p = P.general_store
		local base = facing(p[1], p[2], centre[1], centre[2])
		part(g, v3(18, 10, 14), base * CFrame.new(0, 5, 0), C.plank).Name = "Walls"
		for _, side in { -1, 1 } do
			local roof = part(
				g,
				v3(20, 5, 9),
				base
					* CFrame.new(0, 12.5, side * 3.5)
					* CFrame.Angles(0, if side == 1 then math.pi else 0, 0),
				C.awningA,
				"wedge"
			)
			roof.Name = "Roof"
		end
		local door = part(g, v3(4, 7, 0.4), base * CFrame.new(0, 3.5, -7.1), C.woodDark)
		door.Name = "Door"
		local board = part(g, v3(12, 2.4, 0.4), base * CFrame.new(0, 8.4, -7.2), C.awningB)
		board.Name = "Sign"
		sign(board, "GENERAL STORE", Enum.NormalId.Front, C.ink)
	end

	-- Quest board.
	do
		local p = P.quest_board
		local base = facing(p[1], p[2], centre[1], centre[2])
		for _, sx in { -3.6, 3.6 } do
			part(g, v3(0.8, 9, 0.8), base * CFrame.new(sx, 4.5, 0), C.woodDark).Name = "Post"
		end
		local board = part(g, v3(8, 5, 0.6), base * CFrame.new(0, 5.6, 0), C.plank)
		board.Name = "QuestBoard"
		CollectionService:AddTag(board, "LoxQuestBoard")
		local title = part(g, v3(8.6, 1.4, 0.7), base * CFrame.new(0, 8.8, 0), C.wood)
		sign(title, "QUESTS", Enum.NormalId.Front, C.awningB)
		for i = 1, 4 do
			local note = part(
				g,
				v3(1.6, 2, 0.1),
				base
					* CFrame.new(-2.7 + (i - 1) * 1.8, 5.4 + (i % 2) * 0.5, -0.35)
					* CFrame.Angles(0, 0, math.rad(rng:NextNumber(-8, 8))),
				C.awningB
			)
			note.Name = "Note"
		end
	end

	-- Campfire with logs to sit on.
	do
		local p = P.campfire
		local y = groundAt(p[1], p[2]) or 16
		local c = v3(p[1], y, p[2])
		for i = 0, 7 do
			local a = i / 8 * math.pi * 2
			part(
				g,
				v3(1.6, 1.1, 1.6),
				CFrame.new(c + v3(math.cos(a) * 2.6, 0.5, math.sin(a) * 2.6))
					* CFrame.Angles(0, a, 0.2),
				C.rock[1 + i % 3]
			).Name =
				"FireStone"
		end
		for i = 0, 2 do
			local log = part(
				g,
				v3(4, 0.9, 0.9),
				CFrame.new(c + v3(0, 0.6, 0)) * CFrame.Angles(0, i * 2.1, 0.25),
				C.woodDark
			)
			log.Name = "FireLog"
		end
		local emitter = part(g, v3(1, 1, 1), CFrame.new(c + v3(0, 1, 0)), C.awningA)
		emitter.Transparency = 1
		emitter.CanCollide = false
		local fire = Instance.new("Fire")
		fire.Size = 5
		fire.Heat = 6
		fire.Color = Color3.fromRGB(255, 160, 80)
		fire.SecondaryColor = Color3.fromRGB(255, 220, 140)
		fire.Parent = emitter
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 170, 110)
		light.Range = 22
		light.Brightness = 1.6
		light.Parent = emitter
		for i = 0, 2 do
			local a = i / 3 * math.pi * 2 + 0.5
			local seat = part(
				g,
				v3(7, 1.6, 1.6),
				CFrame.new(c + v3(math.cos(a) * 8, 0.8, math.sin(a) * 8))
					* CFrame.Angles(0, -a + math.pi / 2, 0),
				C.wood,
				"cyl"
			)
			seat.Name = "LogSeat"
			seat.CFrame = CFrame.new(c + v3(math.cos(a) * 8, 0.8, math.sin(a) * 8))
				* CFrame.Angles(0, -a + math.pi / 2, 0)
		end
	end

	-- Spawn.
	do
		local p = P.spawn
		local y = groundAt(p[1], p[2]) or 16
		local spawn = workspace:FindFirstChildOfClass("SpawnLocation")
			or Instance.new("SpawnLocation")
		spawn.Anchored = true
		spawn.Size = v3(8, 0.4, 8)
		spawn.CFrame = CFrame.new(p[1], y + 0.2, p[2])
		spawn.Transparency = 1
		spawn.CanCollide = false
		spawn.Neutral = true
		spawn.Duration = 0
		spawn.Parent = workspace
		local decal = spawn:FindFirstChildOfClass("Decal")
		if decal then
			decal:Destroy()
		end
	end
end

-- Sky: a cream box far out, so the horizon reads warm under classic fog.
do
	local g = group("SkyDome")
	local R, H = 1000, 2000
	local sky = Color3.fromRGB(255, 238, 212)
	local function slab(size: Vector3, pos: Vector3)
		local p = part(g, size, CFrame.new(pos), sky)
		p.Material = Enum.Material.SmoothPlastic
		p.CanCollide = false
		p.CanQuery = false
		p.CastShadow = false
	end
	slab(v3(H, H, 4), v3(0, 0, R))
	slab(v3(H, H, 4), v3(0, 0, -R))
	slab(v3(4, H, H), v3(R, 0, 0))
	slab(v3(4, H, H), v3(-R, 0, 0))
	slab(v3(H, 4, H), v3(0, R, 0))
end

print(`[build_island] {made} parts`)
return made
