--!strict
-- Warmth is the dig timer: it drains in the cold (faster in deeper ice) and
-- refills near a fire. At zero the player blacks out.
--
-- Pure logic: no requires and no Roblox globals, so Lune can test it.

local Warmth = {}

-- drainMultiplier comes from the depth band; each coat level past 1 cuts the drain.
function Warmth.drainPerSecond(drainMultiplier: number, coatLevel: number, config: any): number
	local w = config.Warmth
	return w.baseDrainPerSecond * drainMultiplier * (1 - w.coatReductionPerLevel * (coatLevel - 1))
end

-- The drain with a coat factor already worked out (Logic/Upgrades.coatDrainFactor).
function Warmth.drainWith(drainMultiplier: number, coatFactor: number, config: any): number
	return config.Warmth.baseDrainPerSecond * drainMultiplier * coatFactor
end

-- Second Wind (a Coat fork): once per trip, warmth that hits zero refills instead.
-- Returns the new warmth and whether the refill was used now.
function Warmth.secondWind(warmth: number, available: boolean, config: any): (number, boolean)
	if warmth <= 0 and available then
		return config.Warmth.secondWindRefill, true
	end
	return warmth, false
end

-- How long the current warmth lasts at this drain, or nil when not draining.
function Warmth.secondsLeft(warmth: number, drainPerSecond: number): number?
	if drainPerSecond <= 0 then
		return nil
	end
	return warmth / drainPerSecond
end

-- Which warm zone names where you are when several overlap (a camp sits
-- inside the town's warmth): Camp, then Town, then Heater. nil if none.
local ZONE_RANK = { Camp = 3, Town = 2, Heater = 1 }

function Warmth.pickZone(kinds: { string }): string?
	local best: string? = nil
	local bestRank = 0
	for _, kind in kinds do
		local rank = ZONE_RANK[kind] or 0
		if rank > bestRank then
			best, bestRank = kind, rank
		end
	end
	return best
end

-- The screen mood (Theme.Mood key): "warm" in any warm zone, otherwise
-- "cold1".."cold3" by depth band, colder the deeper you are.
function Warmth.mood(zoneKind: string?, bandIndex: number?): string
	if zoneKind ~= nil then
		return "warm"
	end
	return `cold{bandIndex or 1}`
end

function Warmth.step(current: number, dt: number, isWarm: boolean, drainPerSecond: number, config: any): number
	local w = config.Warmth
	local change = if isWarm then w.refillPerSecond * dt else -drainPerSecond * dt
	return math.clamp(current + change, 0, w.max)
end

function Warmth.isWarning(current: number, config: any): boolean
	local w = config.Warmth
	return current <= w.max * w.warningFraction
end

return Warmth
