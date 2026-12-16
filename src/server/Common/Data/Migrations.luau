--!strict
-- Schema migrations for player profiles. Pure functions, no Roblox APIs, so
-- they are unit tested outside Studio (see tests/).
--
-- To change the shape of saved data:
--   1. Bump CURRENT_VERSION.
--   2. Add steps[<old version>] that transforms old data into the new shape.
--   3. Add a test in tests/Migrations.spec.luau.
-- Steps must be idempotent-safe and must never drop player items.

local Migrations = {}

Migrations.CURRENT_VERSION = 1

-- steps[n] upgrades data from version n to n + 1.
local steps: { [number]: (data: { [string]: any }) -> () } = {}

export type MigrateResult = "ok" | "newer"

-- Upgrades `data` in place. Returns "newer" if the data was written by a newer
-- schema than this server knows, in which case the caller must not use it.
function Migrations.migrate(data: { [string]: any }): MigrateResult
	local version = data.schemaVersion
	if type(version) ~= "number" then
		-- Profiles created before versioning count as version 1.
		version = 1
	end
	if version > Migrations.CURRENT_VERSION then
		return "newer"
	end
	while version < Migrations.CURRENT_VERSION do
		local step = steps[version]
		assert(step, `missing migration step from v{version}`)
		step(data)
		version += 1
	end
	data.schemaVersion = version
	return "ok"
end

-- Exposed for tests only.
Migrations._steps = steps

return Migrations
