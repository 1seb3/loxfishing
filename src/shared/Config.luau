--!strict
-- Non-secret config, replicated to clients. The server never trusts a value a
-- client reports from here.

return table.freeze({
	MAX_PLAYERS = 20,
	PLACE_IDS = table.freeze({
		Menu = 0, -- set after places are created on Roblox
		World = 0,
		Camp = 0,
	}),
})
