--!strict
-- Pure-logic unit tests. Run with the Luau CLI from the repo root:
--   luau tests/run.luau
-- Only modules with no Roblox API dependencies are tested here.

local Migrations = require("../src/server/Common/Data/Migrations")
local TableUtil = require("../src/shared/Util/TableUtil")

local passed, failed = 0, 0
local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
	else
		failed += 1
		print(`FAIL {name}: {err}`)
	end
end
local function eq(a: any, b: any, msg: string?)
	if a ~= b then
		error(`{msg or "values differ"}: expected {tostring(b)}, got {tostring(a)}`, 2)
	end
end

-- Migrations
test("current-version data is left alone", function()
	local data = { schemaVersion = Migrations.CURRENT_VERSION, money = 5 }
	eq(Migrations.migrate(data), "ok")
	eq(data.money, 5)
	eq(data.schemaVersion, Migrations.CURRENT_VERSION)
end)

test("unversioned data is treated as v1", function()
	local data: { [string]: any } = { money = 1 }
	eq(Migrations.migrate(data), "ok")
	eq(data.schemaVersion, Migrations.CURRENT_VERSION)
end)

test("newer data is refused", function()
	local data = { schemaVersion = Migrations.CURRENT_VERSION + 1 }
	eq(Migrations.migrate(data), "newer")
	eq(data.schemaVersion, Migrations.CURRENT_VERSION + 1, "must not be touched")
end)

test("every version below current has a step", function()
	for v = 1, Migrations.CURRENT_VERSION - 1 do
		assert(Migrations._steps[v], `missing step {v}`)
	end
end)

-- TableUtil.reconcile
test("reconcile adds missing keys without overwriting", function()
	local target: { [string]: any } = { money = 10, privacy = { appearOffline = true } }
	local template = {
		money = 0,
		inventory = {},
		privacy = { appearOffline = false, allowFriendJoins = true },
	}
	TableUtil.reconcile(target, template)
	eq(target.money, 10)
	eq(type(target.inventory), "table")
	eq(target.privacy.appearOffline, true)
	eq(target.privacy.allowFriendJoins, true)
end)

test("reconcile copies, never shares, template tables", function()
	local template = { inventory = {}, nested = { a = { 1 } } }
	local t1: { [string]: any }, t2: { [string]: any } = {}, {}
	TableUtil.reconcile(t1, template)
	TableUtil.reconcile(t2, template)
	table.insert(t1.inventory, "fish")
	eq(#t2.inventory, 0)
	eq(#template.inventory, 0)
	assert(t1.nested ~= template.nested, "shared reference")
end)

test("reconcile leaves arrays alone", function()
	local target: { [string]: any } = { inventory = { "a" } }
	TableUtil.reconcile(target, { inventory = { "x", "y" } })
	eq(#target.inventory, 1)
	eq(target.inventory[1], "a")
end)

print(`{passed} passed, {failed} failed`)
if failed > 0 then
	error("tests failed")
end
