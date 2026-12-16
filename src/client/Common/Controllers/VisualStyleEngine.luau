--!strict
-- VisualStyleEngine: LoxFishing's "shader-like" look built only from
-- supported Roblox features (no custom shaders exist). It owns all
-- post-processing, blends colour grading by time of day, and scales effects
-- down on low graphics quality.
--
-- Responsibilities: Lighting properties, ColorCorrection, Bloom, Atmosphere,
-- DepthOfField, SunRays. The world's own textures/materials carry most of the
-- texture (spec 5.2); this only grades and softens.

local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local UserSettings_ = UserSettings()
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Presets = require(ReplicatedStorage.Shared.Visual.LightingPresets)

local VisualStyleEngine = {}

local grade: ColorCorrectionEffect
local bloom: BloomEffect
local dof: DepthOfFieldEffect
local rays: SunRaysEffect

local function lerpNum(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function blend(clock: number): Presets.Preset
	-- Find the presets either side of `clock` on a 24h loop.
	local n = #Presets
	local prev, nextP = Presets[n], Presets[1]
	for i = 1, n do
		local p = Presets[i]
		if p.clock <= clock then
			prev = p
			nextP = Presets[i % n + 1]
		end
	end
	local span = (nextP.clock - prev.clock) % 24
	local t = if span == 0 then 0 else ((clock - prev.clock) % 24) / span
	t = t * t * (3 - 2 * t) -- smoothstep
	return {
		clock = clock,
		ambient = prev.ambient:Lerp(nextP.ambient, t),
		outdoorAmbient = prev.outdoorAmbient:Lerp(nextP.outdoorAmbient, t),
		brightness = lerpNum(prev.brightness, nextP.brightness, t),
		exposure = lerpNum(prev.exposure, nextP.exposure, t),
		tint = prev.tint:Lerp(nextP.tint, t),
		saturation = lerpNum(prev.saturation, nextP.saturation, t),
		contrast = lerpNum(prev.contrast, nextP.contrast, t),
		haze = lerpNum(prev.haze, nextP.haze, t),
		density = lerpNum(prev.density, nextP.density, t),
		atmosphereColor = prev.atmosphereColor:Lerp(nextP.atmosphereColor, t),
		decay = prev.decay:Lerp(nextP.decay, t),
		bloom = lerpNum(prev.bloom, nextP.bloom, t),
	}
end

local function effect<T>(className: string, name: string): T
	local existing = Lighting:FindFirstChild(name)
	if existing then
		existing:Destroy()
	end
	local inst = Instance.new(className :: any)
	inst.Name = name
	inst.Parent = Lighting
	return inst :: any
end

local function qualityLevel(): number
	local ok, level = pcall(function()
		return UserSettings_.GameSettings.SavedQualityLevel.Value
	end)
	if not ok or level == 0 then
		return 6 -- Automatic: assume mid-high
	end
	return level
end

local function apply()
	local p = blend(Lighting.ClockTime)
	Lighting.Ambient = p.ambient
	Lighting.OutdoorAmbient = p.outdoorAmbient
	Lighting.Brightness = p.brightness
	Lighting.ExposureCompensation = p.exposure
	grade.TintColor = p.tint
	grade.Saturation = p.saturation
	grade.Contrast = p.contrast
	-- Classic distance fog (not Atmosphere): it fades the island into the
	-- cream sky dome the way the art direction wants.
	local fogEnd = 1000 - p.density * 800
	Lighting.FogColor = p.atmosphereColor
	Lighting.FogEnd = fogEnd
	Lighting.FogStart = fogEnd * 0.15
	bloom.Intensity = p.bloom

	local q = qualityLevel()
	dof.Enabled = q >= 7
	rays.Enabled = q >= 5
	bloom.Enabled = q >= 3
end

function VisualStyleEngine.init()
	Lighting.EnvironmentDiffuseScale = 0.4
	Lighting.EnvironmentSpecularScale = 0.15
	Lighting.ShadowSoftness = 0.6
	Lighting.GlobalShadows = true

	grade = effect("ColorCorrectionEffect", "LoxGrade")
	bloom = effect("BloomEffect", "LoxBloom")
	bloom.Size = 30
	bloom.Threshold = 1.6
	-- An Atmosphere disables classic fog, so none may exist.
	for _, child in Lighting:GetChildren() do
		if child:IsA("Atmosphere") then
			child:Destroy()
		end
	end
	dof = effect("DepthOfFieldEffect", "LoxDepth")
	dof.FarIntensity = 0.12
	dof.FocusDistance = 60
	dof.InFocusRadius = 70
	dof.NearIntensity = 0
	rays = effect("SunRaysEffect", "LoxRays")
	rays.Intensity = 0.04
	rays.Spread = 0.6
end

function VisualStyleEngine.start()
	apply()
	local accum = 0
	RunService.Heartbeat:Connect(function(dt)
		accum += dt
		if accum >= 0.5 then
			accum = 0
			apply()
		end
	end)
end

return VisualStyleEngine
