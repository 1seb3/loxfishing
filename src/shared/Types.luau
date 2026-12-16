--!strict
-- Shared data shapes. Anything that crosses client/server or is saved lives here.

-- Quality tiers, lowest to highest. Index order matters (bait caps by index).
export type QualityId = "Normal" | "Bronze" | "Silver" | "Gold" | "Diamond" | "Primordial"

-- Variants are an open set so new ones can be added without schema changes.
-- Only "Abyssal" exists at launch.
export type VariantId = string

export type WaterType = "Fresh" | "Salt"

-- One individual catch. Stored per fish; never stacked.
export type FishRecord = {
	uid: string, -- server-generated, unique per player
	speciesId: string,
	size: number, -- centimetres
	quality: QualityId,
	variants: { VariantId },
	zoneId: string,
	caughtAt: number, -- os.time()
	kept: boolean?, -- player marked it to keep; excluded from "sell all"
}

-- Journal entry per species, kept independently of inventory.
export type JournalEntry = {
	qualities: { [QualityId]: boolean },
	variants: { [VariantId]: boolean },
	largest: number,
	smallest: number,
	timesCaught: number,
}

-- Static species definition (content, not save data).
export type SpeciesDef = {
	id: string,
	displayName: string,
	water: WaterType | "Any",
	zones: { string }?, -- nil = any zone of matching water
	rarity: string, -- species rarity bucket id; separate from quality
	baseSize: number, -- centimetres
	baseValue: number,
	difficulty: number,
}

export type PlayerProfile = {
	schemaVersion: number,
	money: number,
	inventory: { FishRecord },
	nextFishId: number,
	journal: { [string]: JournalEntry },
	stats: { [string]: number }, -- upgrade levels by stat id
	bait: { [string]: number }, -- stock by bait id
	baitLicenses: { [string]: boolean },
	lures: { [string]: boolean },
	equipped: { rod: string, bait: string, lure: string },
	cosmetics: { [string]: boolean },
	profile: { displayName: string, icon: string, background: string, bio: string },
	privacy: {
		allowFriendJoins: boolean,
		appearOffline: boolean,
		showCurrentServer: boolean,
		allowFriendRequests: boolean,
		allowInvitations: boolean,
	},
	quests: { [string]: any },
	camp: { [string]: any },
	flags: { [string]: boolean },
	hidden: { campAccessCode: string },
}

return nil
