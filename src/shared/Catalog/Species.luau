--!strict
-- LoxFishing's own species roster. Filled in Phase 4 with original fish.

local Types = require(script.Parent.Parent.Types)

local byId: { [string]: Types.SpeciesDef } = {}

return table.freeze({ byId = byId })
