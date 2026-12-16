--!strict
-- All fishing numbers in one place. Pure data + pure functions, no Roblox
-- APIs, so it is unit tested in tests/run.luau. Every value here is LoxFishing's
-- own and tunable; seb reviews them before launch (docs/BALANCE.md).

local Balance = {}

-- Quality tiers in order (index = order). Kept here as plain strings so this
-- module has no requires.
Balance.QUALITIES = { "Normal", "Bronze", "Silver", "Gold", "Diamond", "Primordial" }
Balance.QUALITY_ORDER = {} :: { [string]: number }
for i, q in Balance.QUALITIES do
	Balance.QUALITY_ORDER[q] = i
end

Balance.QUALITY_VALUE = {
	Normal = 1,
	Bronze = 1.6,
	Silver = 2.5,
	Gold = 4,
	Diamond = 7,
	Primordial = 15,
} :: { [string]: number }

-- Species rarity buckets, separate from quality (spec 8.2).
Balance.RARITY_WEIGHTS = {
	Common = 60,
	Uncommon = 25,
	Rare = 10,
	Legendary = 4,
	Mythic = 1,
} :: { [string]: number }

-- Variants (open set). Chance is per successful bite, independent of
-- species and quality.
Balance.VARIANTS = {
	Abyssal = { chance = 1 / 250, valueMult = 3, difficultyBonus = 1 },
} :: { [string]: { chance: number, valueMult: number, difficultyBonus: number } }

-- Casting and biting.
Balance.MAX_CAST_DISTANCE = 42 -- studs from the player at full charge
Balance.MIN_CAST_DISTANCE = 6
Balance.BITE_CHECK_INTERVAL = 2.5 -- seconds between bite rolls
Balance.HOOK_WINDOW = 2.0 -- seconds to start reeling after a bite

-- Minigame.
Balance.REEL_DECAY = 0.04 -- progress lost per second when not reeling
Balance.ESCAPE_IDLE = 8 -- seconds with no reel/yank before the fish escapes
Balance.YANK_GRACE = 0.04 -- yanks this close before a spot still count (latency)
Balance.MAX_YANKS_PER_SECOND = 14

-- Upgradable stats. level 0 = starting value. Prices are per next level.
export type StatDef = {
	maxLevel: number,
	value: (level: number) -> number,
	price: (level: number) -> number,
}

Balance.STATS = {
	rodPower = { -- resistance removed per yank
		maxLevel = 10,
		value = function(l: number): number
			return 1 + l
		end,
		price = function(l: number): number
			return math.floor(60 * 1.75 ^ l)
		end,
	},
	reelSpeed = { -- meter fill per second
		maxLevel = 10,
		value = function(l: number): number
			return 0.22 * (1 + 0.12 * l)
		end,
		price = function(l: number): number
			return math.floor(50 * 1.7 ^ l)
		end,
	},
	catchChance = { -- bite chance per check
		maxLevel = 10,
		value = function(l: number): number
			return 0.2 + 0.035 * l
		end,
		price = function(l: number): number
			return math.floor(45 * 1.7 ^ l)
		end,
	},
	rodLuck = { -- chance a catch also brings up a coin pouch
		maxLevel = 10,
		value = function(l: number): number
			return 0.02 + 0.012 * l
		end,
		price = function(l: number): number
			return math.floor(40 * 1.65 ^ l)
		end,
	},
} :: { [string]: StatDef }

function Balance.statValue(statId: string, level: number?): number
	local def = Balance.STATS[statId]
	assert(def, `unknown stat {statId}`)
	local l = math.clamp(level or 0, 0, def.maxLevel)
	return def.value(l)
end

-- Size: multiplier on base size. Mostly near 1, with rare big and tiny fish.
-- `r1`, `r2` are uniform [0,1) numbers so callers control randomness.
function Balance.sizeMultiplier(r1: number, r2: number): number
	-- Box-Muller normal, mean 1, sd 0.18, clamped; plus a rare trophy roll.
	local z = math.sqrt(-2 * math.log(math.max(r1, 1e-9))) * math.cos(2 * math.pi * r2)
	local m = 1 + 0.18 * z
	return math.clamp(m, 0.45, 2.2)
end

function Balance.fishValue(
	baseValue: number,
	sizeMult: number,
	quality: string,
	variants: { string }
): number
	local value = baseValue * (sizeMult ^ 0.7) * (Balance.QUALITY_VALUE[quality] or 1)
	for _, v in variants do
		local def = Balance.VARIANTS[v]
		if def then
			value *= def.valueMult
		end
	end
	return math.max(1, math.floor(value + 0.5))
end

-- Sell value of a stored fish. Recomputed from the record (not saved) so a
-- balance change reprices old catches consistently.
function Balance.recordValue(
	baseValue: number,
	baseSize: number,
	size: number,
	quality: string,
	variants: { string }
): number
	return Balance.fishValue(baseValue, size / baseSize, quality, variants)
end

-- Most bait of one kind a player can carry.
Balance.BAIT_CAP = 99

export type SpotSpec = { at: number, resistance: number }

-- Yank spots for a fish. `rand` returns uniform [0,1).
function Balance.spotsFor(
	difficulty: number,
	quality: string,
	sizeMult: number,
	variants: { string },
	rand: () -> number
): { SpotSpec }
	local q = Balance.QUALITY_ORDER[quality] or 1
	local bonus = 0
	for _, v in variants do
		local def = Balance.VARIANTS[v]
		if def then
			bonus += def.difficultyBonus
		end
	end
	local d = difficulty + bonus
	local count = 1
		+ math.floor((d - 1) / 2)
		+ math.floor((q - 1) / 2)
		+ (sizeMult >= 1.4 and 1 or 0)
	count = math.clamp(count, 1, 6)
	local spots: { SpotSpec } = {}
	for i = 1, count do
		local slot = (i - 0.5) / count
		local at = 0.12 + 0.78 * slot + (rand() - 0.5) * (0.5 / count)
		local resistance = 3 + d * 1.5 + (q - 1) * 2
		resistance *= 0.85 + 0.3 * rand()
		resistance *= math.clamp(sizeMult, 0.8, 1.5)
		table.insert(spots, {
			at = math.clamp(at, 0.08, 0.95),
			resistance = math.max(1, math.floor(resistance + 0.5)),
		})
	end
	table.sort(spots, function(a: SpotSpec, b: SpotSpec): boolean
		return a.at < b.at
	end)
	return spots
end

return Balance
