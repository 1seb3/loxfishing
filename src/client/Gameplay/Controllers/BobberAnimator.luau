--!strict
-- Animates every bobber on this client: a gentle float, a hard dip when a fish
-- bites. Purely visual and local; the server only places the bobber.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local RodModel = require(ReplicatedStorage.Shared.Fishing.RodModel)

local BobberAnimator = {}

local bobbers: { [BasePart]: { base: CFrame, seed: number } } = {}

local function track(inst: Instance)
	if inst:IsA("BasePart") then
		bobbers[inst] = { base = inst.CFrame, seed = math.random() * 10 }
		inst:GetPropertyChangedSignal("Parent"):Connect(function()
			if inst.Parent == nil then
				bobbers[inst] = nil
			end
		end)
	end
end

function BobberAnimator.start()
	for _, inst in CollectionService:GetTagged(RodModel.BOBBER_TAG) do
		track(inst)
	end
	CollectionService:GetInstanceAddedSignal(RodModel.BOBBER_TAG):Connect(track)
	CollectionService:GetInstanceRemovedSignal(RodModel.BOBBER_TAG):Connect(function(inst)
		bobbers[inst :: BasePart] = nil
	end)

	RunService.RenderStepped:Connect(function()
		local t = os.clock()
		for part, info in bobbers do
			local y: number
			local tilt = 0
			if part:GetAttribute("Bite") then
				y = -0.35 + math.sin(t * 22 + info.seed) * 0.15
				tilt = math.sin(t * 18) * 0.25
			elseif part:GetAttribute("Reeling") then
				y = math.sin(t * 9 + info.seed) * 0.12
				tilt = math.sin(t * 7) * 0.15
			else
				y = math.sin(t * 1.6 + info.seed) * 0.08
				tilt = math.sin(t * 1.1 + info.seed) * 0.05
			end
			part.CFrame = info.base * CFrame.new(0, y, 0) * CFrame.Angles(tilt, 0, tilt * 0.6)
		end
	end)
end

return BobberAnimator
