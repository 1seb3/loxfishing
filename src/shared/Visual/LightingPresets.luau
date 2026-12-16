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
	{ -- deep night
		clock = 0,
		ambient = Color3.fromRGB(38, 44, 70),
		outdoorAmbient = Color3.fromRGB(52, 60, 96),
		brightness = 0.6,
		exposure = 0.1,
		tint = Color3.fromRGB(196, 206, 255),
		saturation = -0.25,
		contrast = 0.08,
		haze = 1.2,
		density = 0.38,
		atmosphereColor = Color3.fromRGB(92, 104, 150),
		decay = Color3.fromRGB(60, 66, 110),
		bloom = 0.55,
	},
	{ -- morning
		clock = 7,
		ambient = Color3.fromRGB(120, 110, 104),
		outdoorAmbient = Color3.fromRGB(150, 136, 124),
		brightness = 2,
		exposure = 0.05,
		tint = Color3.fromRGB(255, 240, 222),
		saturation = -0.12,
		contrast = 0.06,
		haze = 1.6,
		density = 0.34,
		atmosphereColor = Color3.fromRGB(226, 206, 180),
		decay = Color3.fromRGB(150, 120, 104),
		bloom = 0.35,
	},
	{ -- midday
		clock = 13,
		ambient = Color3.fromRGB(122, 122, 112),
		outdoorAmbient = Color3.fromRGB(150, 148, 134),
		brightness = 2.4,
		exposure = 0,
		tint = Color3.fromRGB(255, 248, 236),
		saturation = -0.1,
		contrast = 0.05,
		haze = 0.9,
		density = 0.27,
		atmosphereColor = Color3.fromRGB(206, 214, 214),
		decay = Color3.fromRGB(116, 132, 140),
		bloom = 0.25,
	},
	{ -- dusk
		clock = 18.5,
		ambient = Color3.fromRGB(126, 100, 100),
		outdoorAmbient = Color3.fromRGB(160, 118, 108),
		brightness = 1.7,
		exposure = 0.05,
		tint = Color3.fromRGB(255, 224, 206),
		saturation = -0.06,
		contrast = 0.08,
		haze = 1.8,
		density = 0.36,
		atmosphereColor = Color3.fromRGB(232, 170, 140),
		decay = Color3.fromRGB(140, 90, 100),
		bloom = 0.45,
	},
	{ -- late evening
		clock = 21,
		ambient = Color3.fromRGB(60, 58, 88),
		outdoorAmbient = Color3.fromRGB(78, 74, 110),
		brightness = 0.9,
		exposure = 0.1,
		tint = Color3.fromRGB(214, 210, 255),
		saturation = -0.2,
		contrast = 0.08,
		haze = 1.4,
		density = 0.36,
		atmosphereColor = Color3.fromRGB(110, 104, 160),
		decay = Color3.fromRGB(70, 64, 110),
		bloom = 0.5,
	},
}

return presets
