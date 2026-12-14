--!strict
-- Workbench upgrades. Four tracks (Pick, Pack, Coat, Forge) run from level 1 to
-- Config.Upgrades.maxLevel. From forkLevel, Pick, Pack and Coat each fork into
-- a choice of two (swapped for free):
--
--   Pick   WideSwing (each hit also chips the blocks either side)
--          IceBreaker (more damage in hard ice)
--   Pack   BigPack (holds 50% more)       OreSense (hidden ore nearby glows)
--   Coat   ThickCoat (drains even slower) SecondWind (one refill per trip)
--
-- Pure logic: no requires and no Roblox globals, so Lune can test it.

local Upgrades = {}

-- Coins to buy the next level, or nil at the top.
function Upgrades.costToNext(level: number, config: any): number?
	return config.Upgrades.costs[level]
end

-- Whether a track at `level` can be bought up with `coins`.
-- Reasons: "max" (already at the top), "coins" (not enough).
function Upgrades.buyCheck(level: number, coins: number, config: any): (boolean, string?)
	local cost = Upgrades.costToNext(level, config)
	if cost == nil then
		return false, "max"
	elseif coins < cost then
		return false, "coins"
	end
	return true, nil
end

function Upgrades.isFork(track: string, forkId: string, config: any): boolean
	local forks = config.Upgrades.forks[track]
	return forks ~= nil and table.find(forks, forkId) ~= nil
end

-- The fork that's in effect: the chosen one, once the track reaches forkLevel.
function Upgrades.activeFork(level: number, fork: string?, config: any): string?
	if level < config.Upgrades.forkLevel or fork == nil or fork == "" then
		return nil
	end
	return fork
end

function Upgrades.pickDamage(level: number, fork: string?, bandHardness: number, config: any): number
	local damage = config.Mining.pickDamage[level]
	local breaker = config.Mining.iceBreaker
	if fork == "IceBreaker" and bandHardness >= breaker.minHardness then
		damage *= breaker.damageMultiplier
	end
	return damage
end

function Upgrades.packCapacity(level: number, fork: string?, config: any): number
	local capacity = config.Pack.capacityByLevel[level]
	if fork == "BigPack" then
		capacity = math.floor(capacity * config.Pack.bigPackMultiplier)
	end
	return capacity
end

-- Multiplies the cold drain: 1 at level 1, lower with each level.
function Upgrades.coatDrainFactor(level: number, fork: string?, config: any): number
	local w = config.Warmth
	local factor = 1 - w.coatReductionPerLevel * (level - 1)
	if fork == "ThickCoat" then
		factor *= w.thickCoatDrainMultiplier
	end
	return factor
end

-- Seconds per ore, and how much ore the Forge holds.
function Upgrades.forgeStats(level: number, config: any): (number, number)
	return config.Forge.secondsPerOreByLevel[level], config.Forge.capacityByLevel[level]
end

-- What a track does at a level, for the Workbench (forks are described apart).
function Upgrades.effectText(track: string, level: number, config: any): string
	if track == "Pick" then
		return `Damage {config.Mining.pickDamage[level]}`
	elseif track == "Pack" then
		return `Holds {Upgrades.packCapacity(level, nil, config)} ore`
	elseif track == "Coat" then
		local slower = math.floor((1 - Upgrades.coatDrainFactor(level, nil, config)) * 100 + 0.5)
		return if slower <= 0 then "Normal cold" else `Cold drains {slower}% slower`
	elseif track == "Forge" then
		local seconds, capacity = Upgrades.forgeStats(level, config)
		return `{seconds}s per ore, holds {capacity}`
	end
	return ""
end

return Upgrades
