--!strict
-- Default player profile. Pure data, no Roblox APIs.
--
-- Adding a field: add it here (and to Shared/Types PlayerProfile). Existing
-- players get it automatically when their profile is reconciled on load.
-- Renaming, moving or reshaping a field: add a migration in Migrations.luau
-- and bump CURRENT_VERSION there. Never delete fields without a migration.

local Migrations = require(script.Parent.Migrations)

local Template = {}

Template.data = {
	schemaVersion = Migrations.CURRENT_VERSION,

	money = 0,

	-- Individual catches, never stacked (FishRecord).
	inventory = {},
	-- Next uid suffix for FishRecord.uid; only ever increases.
	nextFishId = 1,

	-- Discoveries by speciesId (JournalEntry). Independent of inventory.
	journal = {},

	-- Upgrade levels by stat id (rodPower, reelSpeed, catchChance, rodLuck, tacklebox).
	stats = {},

	bait = {}, -- stock by bait id
	baitLicenses = {}, -- owned licenses by bait id
	lures = {}, -- owned lures by lure id
	equipped = {
		rod = "",
		bait = "",
		lure = "",
	},

	cosmetics = {}, -- owned cosmetic ids
	profile = {
		displayName = "",
		icon = "",
		background = "",
		bio = "",
	},
	privacy = {
		allowFriendJoins = true,
		appearOffline = false,
		showCurrentServer = true,
		allowFriendRequests = true,
		allowInvitations = true,
	},
	quests = {},

	-- Personal camp settings (layout/customisation later, see spec 12.2).
	camp = {},

	-- Free-form flags for one-off discoveries and tutorials.
	flags = {},

	-- Server-only values (never replicated), e.g. the reserved-server access
	-- code that keeps a player's camp the same server between visits.
	hidden = {
		campAccessCode = "",
	},
}

-- Sections sent to the owning client. Anything not listed stays server-only.
Template.replicated = {
	"money",
	"inventory",
	"journal",
	"stats",
	"bait",
	"baitLicenses",
	"lures",
	"equipped",
	"cosmetics",
	"profile",
	"privacy",
	"quests",
	"camp",
	"flags",
}

return Template
