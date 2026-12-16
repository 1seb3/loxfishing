--!strict
-- Fishing zones. In the world, a water volume part tagged "FishingZone" with
-- attribute ZoneId = <id> marks where a zone's fish bite.

export type ZoneDef = {
	id: string,
	displayName: string,
	water: "Fresh" | "Salt",
	species: { string }, -- species ids that can bite here
}

local byId: { [string]: ZoneDef } = {
	pond = {
		id = "pond",
		displayName = "Camp Pond",
		water = "Fresh",
		species = {
			"pebble_minnow",
			"mossback_perch",
			"puddle_bream",
			"copper_carp",
			"reedtail_pike",
			"whisker_cat",
			"lantern_gudgeon",
			"old_kettle",
		},
	},
}

return table.freeze({ byId = byId, TAG = "FishingZone" })
