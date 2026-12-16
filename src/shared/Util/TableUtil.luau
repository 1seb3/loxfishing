--!strict
-- Pure table helpers. No Roblox APIs, so they run in unit tests too.

local TableUtil = {}

function TableUtil.deepCopy<T>(value: T): T
	if type(value) ~= "table" then
		return value :: any
	end
	local out = {}
	for k, v in value :: any do
		out[k] = TableUtil.deepCopy(v)
	end
	return out :: any
end

-- Fills keys missing from `target` with copies of `template` values, recursing
-- into dictionary tables. Never removes or overwrites existing keys.
function TableUtil.reconcile(target: { [any]: any }, template: { [any]: any })
	for k, v in template do
		if target[k] == nil then
			target[k] = TableUtil.deepCopy(v)
		elseif type(v) == "table" and type(target[k]) == "table" and next(v) ~= nil and #v == 0 then
			TableUtil.reconcile(target[k], v)
		end
	end
end

return TableUtil
