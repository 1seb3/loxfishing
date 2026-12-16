--!strict
-- Colour grading and atmosphere presets keyed by time of day. The client
-- VisualStyleEngine blends between neighbours as the clock moves. Tune here.

export type Preset = {
	clock: number, -- hour this preset is centred on
	ambient: Color3,
	outdoorAmbient: Color3,
	brightness: number,
	exposure: number,
	-- ColorCorrection
	tint: Color3,
	saturation: number,
	contrast: number,
	-- Atmosphere
	haze: number,
	density: number,
	atmosphereColor: Color3,
	decay: Color3,
	-- Bloom
	bloom: number,
}

local presets: { Preset } = {
	{ -- deep night: soft blue, still hazy
		clock = 0,
		ambient = Color3.fromRGB(43, 44, 70),
		outdoorAmbient = Color3.fromRGB(54, 57, 87),
		brightness = 0.7,
		exposure = 0.15,
		tint = Color3.fromRGB(206, 210, 255),
		saturation = -0.15,
		contrast = 0.04,
		haze = 2,
		density = 0.4,
		atmosphereColor = Color3.fromRGB(96, 100, 150),
		decay = Color3.fromRGB(64, 66, 112),
		bloom = 0.5,
	},
	{ -- morning: peach haze
		clock = 7,
		ambient = Color3.fromRGB(102, 88, 78),
		outdoorAmbient = Color3.fromRGB(129, 111, 95),
		brightness = 2,
		exposure = 0.05,
		tint = Color3.fromRGB(255, 236, 214),
		saturation = 0,
		contrast = 0.02,
		haze = 2.6,
		density = 0.42,
		atmosphereColor = Color3.fromRGB(255, 224, 194),
		decay = Color3.fromRGB(236, 184, 150),
		bloom = 0.25,
	},
	{ -- midday: warm cream fog, soft shadows
		clock = 13,
		ambient = Color3.fromRGB(102, 97, 87),
		outdoorAmbient = Color3.fromRGB(133, 126, 108),
		brightness = 2.6,
		exposure = 0,
		tint = Color3.fromRGB(255, 246, 228),
		saturation = 0.05,
		contrast = 0.03,
		haze = 2.4,
		density = 0.38,
		atmosphereColor = Color3.fromRGB(255, 240, 214),
		decay = Color3.fromRGB(232, 206, 170),
		bloom = 0.2,
	},
	{ -- dusk: apricot
		clock = 18.5,
		ambient = Color3.fromRGB(95, 73, 70),
		outdoorAmbient = Color3.fromRGB(125, 89, 78),
		brightness = 1.8,
		exposure = 0.05,
		tint = Color3.fromRGB(255, 222, 196),
		saturation = 0.02,
		contrast = 0.05,
		haze = 2.6,
		density = 0.42,
		atmosphereColor = Color3.fromRGB(255, 190, 150),
		decay = Color3.fromRGB(220, 130, 110),
		bloom = 0.4,
	},
	{ -- late evening: lavender
		clock = 21,
		ambient = Color3.fromRGB(57, 54, 78),
		outdoorAmbient = Color3.fromRGB(70, 66, 95),
		brightness = 1,
		exposure = 0.1,
		tint = Color3.fromRGB(222, 214, 255),
		saturation = -0.1,
		contrast = 0.05,
		haze = 2.2,
		density = 0.4,
		atmosphereColor = Color3.fromRGB(140, 126, 180),
		decay = Color3.fromRGB(90, 80, 130),
		bloom = 0.45,
	},
}

return presets
