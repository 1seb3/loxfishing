--!strict
-- Builds the low-poly rod, bobber and fishing line from code, so rods stay
-- data-driven (Catalog/Rods) and need no uploaded meshes yet. Replaced by
-- authored models later without touching FishingService.

local CollectionService = game:GetService("CollectionService")

local RodModel = {}

RodModel.BOBBER_TAG = "LoxBobber"

local function part(name: string, size: Vector3, color: Color3, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then
		p.Shape = shape
	end
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = false
	return p
end

local function weld(a: BasePart, b: BasePart, offset: CFrame)
	b.CFrame = a.CFrame * offset
	local w = Instance.new("WeldConstraint")
	w.Part0 = a
	w.Part1 = b
	w.Parent = b
end

export type RodLook = {
	handleColor: Color3,
	blankColor: Color3,
	accentColor: Color3,
}

-- Rod points along its local -Z from the grip. Total length ~6 studs.
function RodModel.build(look: RodLook): Model
	local model = Instance.new("Model")
	model.Name = "LoxRod"

	local grip =
		part("Grip", Vector3.new(1.1, 0.28, 0.28), look.handleColor, Enum.PartType.Cylinder)
	grip.Parent = model
	model.PrimaryPart = grip

	local cork = part(
		"Cork",
		Vector3.new(0.5, 0.34, 0.34),
		Color3.fromRGB(196, 160, 118),
		Enum.PartType.Cylinder
	)
	cork.Parent = model
	weld(grip, cork, CFrame.new(-0.55, 0, 0))

	local reel = part("Reel", Vector3.new(0.18, 0.5, 0.5), look.accentColor, Enum.PartType.Cylinder)
	reel.Parent = model
	weld(grip, reel, CFrame.new(-0.2, -0.32, 0) * CFrame.Angles(0, math.rad(90), 0))

	local blank1 =
		part("Blank1", Vector3.new(2.6, 0.16, 0.16), look.blankColor, Enum.PartType.Cylinder)
	blank1.Parent = model
	weld(grip, blank1, CFrame.new(1.85, 0, 0))

	local wrap = part("Wrap", Vector3.new(0.12, 0.2, 0.2), look.accentColor, Enum.PartType.Cylinder)
	wrap.Parent = model
	weld(grip, wrap, CFrame.new(3.1, 0, 0))

	local blank2 =
		part("Blank2", Vector3.new(2.2, 0.1, 0.1), look.blankColor, Enum.PartType.Cylinder)
	blank2.Parent = model
	weld(grip, blank2, CFrame.new(4.25, 0, 0))

	local tip = Instance.new("Attachment")
	tip.Name = "Tip"
	tip.Position = Vector3.new(1.1, 0, 0)
	tip.Parent = blank2

	local beam = Instance.new("Beam")
	beam.Name = "Line"
	beam.Attachment0 = tip
	beam.Width0 = 0.03
	beam.Width1 = 0.03
	beam.FaceCamera = true
	beam.Color = ColorSequence.new(Color3.fromRGB(235, 232, 220))
	beam.Transparency = NumberSequence.new(0.15)
	beam.CurveSize0 = 0
	beam.CurveSize1 = -2
	beam.Segments = 12
	beam.Enabled = false
	beam.Parent = blank2

	return model
end

-- Welds the rod into the character's right hand, angled up and forward.
function RodModel.attach(model: Model, character: Model): boolean
	local hand = character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")
	if not hand or not hand:IsA("BasePart") then
		return false
	end
	local grip = model.PrimaryPart :: BasePart
	-- Grip along X; point it forward (-Z of hand) and tilt up.
	grip.CFrame = hand.CFrame
		* CFrame.new(0, -0.25, -0.2)
		* CFrame.Angles(0, math.rad(90), 0)
		* CFrame.Angles(0, 0, math.rad(35))
	local w = Instance.new("WeldConstraint")
	w.Part0 = hand
	w.Part1 = grip
	w.Parent = grip
	model.Parent = character
	return true
end

function RodModel.buildBobber(): BasePart
	local bobber =
		part("Bobber", Vector3.new(0.6, 0.6, 0.6), Color3.fromRGB(214, 78, 62), Enum.PartType.Ball)
	bobber.Anchored = true
	bobber.CFrame = CFrame.new()
	local cap = part(
		"Cap",
		Vector3.new(0.3, 0.62, 0.62),
		Color3.fromRGB(240, 234, 220),
		Enum.PartType.Cylinder
	)
	cap.Parent = bobber
	weld(bobber, cap, CFrame.new(0, 0.12, 0) * CFrame.Angles(0, 0, math.rad(90)))
	local stick = part("Stick", Vector3.new(0.08, 0.5, 0.08), Color3.fromRGB(60, 48, 40))
	stick.Parent = bobber
	weld(bobber, stick, CFrame.new(0, 0.5, 0))
	local attach = Instance.new("Attachment")
	attach.Name = "LineEnd"
	attach.Position = Vector3.new(0, 0.7, 0)
	attach.Parent = bobber
	CollectionService:AddTag(bobber, RodModel.BOBBER_TAG)
	return bobber
end

function RodModel.setLineTarget(model: Model, bobber: BasePart?)
	local beam = model:FindFirstChild("Line", true) :: Beam?
	if not beam then
		return
	end
	if bobber then
		beam.Attachment1 = bobber:FindFirstChild("LineEnd") :: Attachment
		beam.Enabled = true
	else
		beam.Attachment1 = nil
		beam.Enabled = false
	end
end

return RodModel
