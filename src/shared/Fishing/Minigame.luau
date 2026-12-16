--!strict
-- The reel-and-yank minigame as a pure state machine. The server runs it as
-- the authority; the client runs the same code for instant feedback. No
-- Roblox APIs, so it is unit tested.
--
-- Holding reel fills `progress` toward 1. Each uncleared yank spot blocks
-- progress at its position until yanks bring its resistance to 0. Not
-- reeling lets the meter slip back slowly. Doing nothing for too long lets
-- the fish escape.

local Balance = require(script and script.Parent.Balance or "./Balance")

export type Spot = { at: number, resistance: number, remaining: number }

export type State = {
	progress: number,
	spots: { Spot },
	reelSpeed: number,
	power: number,
	idle: number,
	done: boolean,
	escaped: boolean,
	yankTimes: { number },
}

local Minigame = {}

function Minigame.new(spots: { Balance.SpotSpec }, reelSpeed: number, power: number): State
	local list = {}
	for _, s in spots do
		table.insert(list, { at = s.at, resistance = s.resistance, remaining = s.resistance })
	end
	return {
		progress = 0,
		spots = list,
		reelSpeed = reelSpeed,
		power = power,
		idle = 0,
		done = false,
		escaped = false,
		yankTimes = {},
	}
end

function Minigame.nextSpot(state: State): Spot?
	for _, spot in state.spots do
		if spot.remaining > 0 then
			return spot
		end
	end
	return nil
end

function Minigame.isBlocked(state: State): boolean
	local spot = Minigame.nextSpot(state)
	return spot ~= nil and state.progress >= spot.at - 1e-6
end

-- True when the meter is at (or within latency grace of) an uncleared spot,
-- so a press counts as a yank. Use this for input, not isBlocked: the meter
-- slips back a little between taps.
function Minigame.canYank(state: State): boolean
	local spot = Minigame.nextSpot(state)
	return spot ~= nil and state.progress >= spot.at - Balance.YANK_GRACE
end

function Minigame.step(state: State, dt: number, reeling: boolean)
	if state.done or state.escaped then
		return
	end
	local spot = Minigame.nextSpot(state)
	local cap = if spot then spot.at else 1
	if reeling then
		state.progress = math.min(state.progress + state.reelSpeed * dt, cap)
		state.idle = 0
	else
		state.progress = math.max(0, state.progress - Balance.REEL_DECAY * dt)
		state.idle += dt
		if state.idle >= Balance.ESCAPE_IDLE then
			state.escaped = true
			return
		end
	end
	if spot == nil and state.progress >= 1 then
		state.done = true
	end
end

-- Applies one yank at time `now` (seconds). Returns true if it hit a spot.
function Minigame.yank(state: State, now: number): boolean
	if state.done or state.escaped then
		return false
	end
	-- Rate limit: drop yanks beyond the max per rolling second.
	local times = state.yankTimes
	while #times > 0 and now - times[1] > 1 do
		table.remove(times, 1)
	end
	if #times >= Balance.MAX_YANKS_PER_SECOND then
		return false
	end
	table.insert(times, now)
	state.idle = 0

	local spot = Minigame.nextSpot(state)
	if spot == nil or not Minigame.canYank(state) then
		return false
	end
	spot.remaining = math.max(0, spot.remaining - state.power)
	return true
end

return Minigame
