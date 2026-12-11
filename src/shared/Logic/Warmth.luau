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
