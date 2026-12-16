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

-- Fishing balance, roll and minigame
local Balance = require("../src/shared/Fishing/Balance")
local Roll = require("../src/shared/Fishing/Roll")
local Minigame = require("../src/shared/Fishing/Minigame")

local function seeded(seed: number): () -> number
	local x = seed
	return function()
		x = (1103515245 * x + 12345) % 2147483648
		return x / 2147483648
	end
end

test("quality never exceeds bait cap", function()
	local rand = seeded(7)
	local weights = { Normal = 1, Bronze = 1, Silver = 1, Gold = 1, Diamond = 1, Primordial = 1 }
	for _ = 1, 2000 do
		local q = Roll.quality("Silver", weights, rand)
		assert(Balance.QUALITY_ORDER[q] <= 3, `got {q}`)
	end
end)

test("starter bait only gives Normal", function()
	local rand = seeded(3)
	for _ = 1, 500 do
		eq(Roll.quality("Normal", { Normal = 1 }, rand), "Normal")
	end
end)

test("species roll follows rarity weights roughly", function()
	local rand = seeded(11)
	local pool = { { id = "c", rarity = "Common" }, { id = "l", rarity = "Legendary" } }
	local counts = { c = 0, l = 0 }
	for _ = 1, 6400 do
		local s = Roll.species(pool, rand)
		counts[(s :: any).id] += 1
	end
	local ratio = counts.c / counts.l
	assert(ratio > 10 and ratio < 20, `ratio {ratio}`) -- expected 15
end)

test("variant chance is roughly 1 in 250", function()
	local rand = seeded(5)
	local hits = 0
	for _ = 1, 50000 do
		if #Roll.variants(rand) > 0 then
			hits += 1
		end
	end
	assert(hits > 120 and hits < 290, `hits {hits}`) -- expected 200
end)

test("spots are sorted, in range, 1..6", function()
	local rand = seeded(9)
	for d = 1, 6 do
		for _, q in Balance.QUALITIES do
			local spots = Balance.spotsFor(d, q, 1.6, { "Abyssal" }, rand)
			assert(#spots >= 1 and #spots <= 6)
			for i, s in spots do
				assert(s.at >= 0.08 and s.at <= 0.95)
				assert(s.resistance >= 1)
				if i > 1 then
					assert(spots[i - 1].at <= s.at)
				end
			end
		end
	end
end)

test("value grows with quality and variant", function()
	local n = Balance.fishValue(10, 1, "Normal", {})
	local g = Balance.fishValue(10, 1, "Gold", {})
	local ga = Balance.fishValue(10, 1, "Gold", { "Abyssal" })
	assert(n < g and g < ga, `{n} {g} {ga}`)
end)

test("size multiplier stays clamped", function()
	local rand = seeded(13)
	for _ = 1, 5000 do
		local m = Balance.sizeMultiplier(rand(), rand())
		assert(m >= 0.45 and m <= 2.2)
	end
end)

test("minigame: reeling stops at spot until yanked, then completes", function()
	local g = Minigame.new({ { at = 0.5, resistance = 3 } }, 0.5, 1)
	for _ = 1, 60 do
		Minigame.step(g, 0.05, true)
	end
	eq(g.progress, 0.5, "blocked at spot")
	assert(Minigame.isBlocked(g))
	assert(not g.done)
	for i = 1, 3 do
		assert(Minigame.yank(g, i * 0.2), "yank should hit")
	end
	for _ = 1, 40 do
		Minigame.step(g, 0.05, true)
	end
	assert(g.done, "should complete")
end)

test("minigame: tapping (release then press) still yanks after slight slip", function()
	local g = Minigame.new({ { at = 0.5, resistance = 2 } }, 0.5, 1)
	for _ = 1, 40 do
		Minigame.step(g, 0.05, true)
	end
	Minigame.step(g, 0.05, false) -- released between taps: meter slips
	assert(not Minigame.isBlocked(g), "slipped below spot")
	assert(Minigame.canYank(g), "still within grace")
	assert(Minigame.yank(g, 1), "tap counts")
end)

test("minigame: yank far from spot is wasted", function()
	local g = Minigame.new({ { at = 0.6, resistance = 2 } }, 0.5, 1)
	assert(not Minigame.yank(g, 0))
	eq(g.spots[1].remaining, 2)
end)

test("minigame: idle fish escapes", function()
	local g = Minigame.new({ { at = 0.6, resistance = 2 } }, 0.5, 1)
	for _ = 1, 200 do
		Minigame.step(g, 0.05, false)
	end
	assert(g.escaped)
end)

test("minigame: yank rate limit", function()
	local g = Minigame.new({ { at = 0.0, resistance = 1000 } }, 0.5, 1)
	g.progress = 0
	local hits = 0
	for i = 1, 100 do
		if Minigame.yank(g, i * 0.001) then
			hits += 1
		end
	end
	eq(hits, Balance.MAX_YANKS_PER_SECOND)
end)

-- Routing / join gate (spec 13.3a)
local Routing = require("../src/shared/Routing")

test("join gate: no ticket (friend-follow) is refused", function()
	eq(Routing.admits("World", 1, true, nil, nil), false)
	eq(Routing.admits("World", 1, true, nil, 12345), false)
end)

test("join gate: matching ticket is admitted", function()
	eq(Routing.admits("World", 1, true, { dest = "World", issued = 0 }, nil), true)
	eq(Routing.admits("Camp", 7, true, { dest = "Camp", owner = 7, issued = 0 }, nil), true)
end)

test("join gate: wrong place or someone else's camp is refused", function()
	eq(Routing.admits("Camp", 1, true, { dest = "World", issued = 0 }, nil), false)
	eq(Routing.admits("Camp", 1, true, { dest = "Camp", owner = 2, issued = 0 }, nil), false)
	eq(Routing.admits("World", 1, true, { dest = "Camp", owner = 1, issued = 0 }, nil), false)
end)

test("join gate: store outage never admits unknown sources", function()
	eq(Routing.admits("World", 1, false, nil, nil), false)
	eq(Routing.admits("World", 1, false, nil, 0), false)
end)

print(`{passed} passed, {failed} failed`)
if failed > 0 then
	error("tests failed")
end
