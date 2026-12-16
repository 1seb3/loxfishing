--!strict
-- Fishing zones. In the world, a water volume part tagged "FishingZone" with
-- attribute ZoneId = <id> marks where a zone's fish bite.

export type ZoneDef = {
	id: string,
	displayName: string,
	water: "Fresh" | "Salt",
	species: { string }, -- species ids that can bite here
}

local POND = {
	"pebble_minnow",
	"mossback_perch",
	"puddle_bream",
	"copper_carp",
	"whisker_cat",
	"lantern_gudgeon",
	"old_kettle",
}

local byId: { [string]: ZoneDef } = {
	pond = {
		id = "pond",
		displayName = "Ponds",
		water = "Fresh",
		species = POND,
	},
	lake = {
		id = "lake",
		displayName = "Lox Lake",
		water = "Fresh",
		species = {
			"mossback_perch",
			"puddle_bream",
			"copper_carp",
			"reedtail_pike",
			"fog_trout",
			"whisker_cat",
			"lantern_gudgeon",
			"stonejaw_sturgeon",
			"glimmer_axolotl",
		},
	},
	river = {
		id = "river",
		displayName = "Heights River",
		water = "Fresh",
		species = {
			"pebble_minnow",
			"riffle_dace",
			"speckled_char",
			"fog_trout",
			"reedtail_pike",
			"falls_leaper",
			"glimmer_axolotl",
		},
	},
	ocean = {
		id = "ocean",
		displayName = "Open Sea",
		water = "Salt",
		species = {
			"silver_sprat",
			"tidepool_goby",
			"harbor_flounder",
			"kelp_snapper",
			"ribbon_eel",
			"barnacle_grouper",
			"glass_squid",
			"drift_marlin",
			"moon_angler",
		},
	},
}

return table.freeze({ byId = byId, TAG = "FishingZone" })
