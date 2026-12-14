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

-- Whether the next level waits for the Supply Cabin (levels from
-- Config.Cabin.unlocksFromLevel open once it's searched; Logic/Explore).
function Upgrades.isLocked(level: number, cabinSearched: boolean, config: any): boolean
	return Upgrades.costToNext(level, config) ~= nil
		and level + 1 >= config.Cabin.unlocksFromLevel
		and not cabinSearched
end

-- Whether a track at `level` can be bought up with `coins`.
-- Reasons: "max" (already at the top), "cabin" (needs the Supply Cabin),
-- "coins" (not enough). cabinSearched defaults to true.
function Upgrades.buyCheck(level: number, coins: number, config: any, cabinSearched: boolean?): (boolean, string?)
	local cost = Upgrades.costToNext(level, config)
	if cost == nil then
		return false, "max"
	elseif Upgrades.isLocked(level, cabinSearched ~= false, config) then
		return false, "cabin"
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

-- Same as LoopText.duration (pure modules don't require each other).
local function duration(seconds: number): string
	local s = math.max(0, math.ceil(seconds - 1e-6))
	if s < 60 then
		return `{s}s`
	end
	return string.format("%dm %02ds", math.floor(s / 60), s % 60)
end

function Upgrades.isTrack(track: string, config: any): boolean
	return table.find(config.Upgrades.tracks, track) ~= nil
end

export type BandSwings = { name: string, ice: number, ore: number }

-- Swings to break plain ice and an ore block at the front of each band, for a
-- pick level and fork. Matches Logic/Mining.hitsFor (not thawed).
function Upgrades.swingsByBand(level: number, fork: string?, config: any): { BandSwings }
	local oreBonus = 0
	for _, ore in config.Ores do
		oreBonus = math.max(oreBonus, ore.hardnessBonus)
	end
	local result: { BandSwings } = {}
	for _, band in config.Bands do
		local damage = Upgrades.pickDamage(level, fork, band.hardness, config)
		table.insert(result, {
			name = band.name,
			ice = math.max(1, math.ceil(band.hardness / damage)),
			ore = math.max(1, math.ceil((band.hardness + oreBonus) / damage)),
		})
	end
	return result
end

-- The two bands worth talking about: the deepest band reached and the next
-- one, or the one before it if that's already the last.
local function nearbyBands(deepestBand: number?, count: number): { number }
	local deepest = math.clamp(deepestBand or 1, 1, count)
	if count == 1 then
		return { 1 }
	elseif deepest < count then
		return { deepest, deepest + 1 }
	end
	return { deepest - 1, deepest }
end

export type BenefitContext = {
	fork: string?, -- the track's chosen fork ("" or nil for none)
	deepestBand: number?, -- the deepest band the player has mined in (1 if unknown)
	packCapacity: number?, -- the player's pack size (for the Forge)
}

-- What buying the next level means in play, for the Workbench's second line:
-- swings saved, how long a full warmth bar lasts, ore carried, smelting time.
-- Empty at the top level.
function Upgrades.benefitText(track: string, level: number, config: any, context: BenefitContext?): string
	if Upgrades.costToNext(level, config) == nil then
		return ""
	end
	local ctx: BenefitContext = context or {}
	local forkNow = Upgrades.activeFork(level, ctx.fork, config)
	local forkNext = Upgrades.activeFork(level + 1, ctx.fork, config)
	local bands = config.Bands
	local nearby = nearbyBands(ctx.deepestBand, #bands)

	if track == "Pick" then
		local now = Upgrades.swingsByBand(level, forkNow, config)
		local nxt = Upgrades.swingsByBand(level + 1, forkNext, config)
		local function change(i: number): string?
			local bits = {}
			if nxt[i].ice < now[i].ice then
				table.insert(bits, `{now[i].ice} → {nxt[i].ice}`)
			end
			if nxt[i].ore < now[i].ore then
				table.insert(bits, `ore {now[i].ore} → {nxt[i].ore}`)
			end
			return if #bits > 0 then `{now[i].name} {table.concat(bits, ", ")}` else nil
		end
		local parts = {}
		for _, i in nearby do
			local text = change(i)
			if text then
				table.insert(parts, text)
			end
		end
		if #parts == 0 then -- nothing changes nearby: name the shallowest bands it helps
			for i = 1, #bands do
				local text = change(i)
				if text and #parts < 2 then
					table.insert(parts, text)
				end
			end
		end
		return if #parts > 0 then `Swings: {table.concat(parts, " · ")}` else ""
	elseif track == "Coat" then
		local w = config.Warmth
		local parts = {}
		for _, i in nearby do
			local drain = w.baseDrainPerSecond * bands[i].drain
			local before = w.max / (drain * Upgrades.coatDrainFactor(level, forkNow, config))
			local after = w.max / (drain * Upgrades.coatDrainFactor(level + 1, forkNext, config))
			table.insert(parts, `{bands[i].name} {duration(before)} → {duration(after)}`)
		end
		return `Full bar lasts: {table.concat(parts, " · ")}`
	elseif track == "Pack" then
		local more = Upgrades.packCapacity(level + 1, forkNext, config) - Upgrades.packCapacity(level, forkNow, config)
		return `Carry {more} more ore each trip`
	elseif track == "Forge" then
		local pack = ctx.packCapacity or config.Pack.capacityByLevel[1]
		local before = Upgrades.forgeStats(level, config)
		local after = Upgrades.forgeStats(level + 1, config)
		return `A full pack smelts in {duration(pack * before)} → {duration(pack * after)}`
	end
	return ""
end

-- What to work toward: the pinned track while it can still level up, else the
-- cheapest next level (ties in Config.Upgrades.goalOrder). Levels waiting for
-- the Supply Cabin are skipped (cabinSearched defaults to true). Returns the
-- track and its cost, or nil, plus whether the cabin is all that's left.
function Upgrades.nextGoal(
	levels: { [string]: number },
	pinned: string?,
	config: any,
	cabinSearched: boolean?
): (string?, number?, boolean)
	local open = cabinSearched ~= false
	local function levelOf(track: string): number
		return levels[track] or 1
	end
	local function buyable(track: string): number?
		local level = levelOf(track)
		if Upgrades.isLocked(level, open, config) then
			return nil
		end
		return Upgrades.costToNext(level, config)
	end
	if pinned ~= nil and pinned ~= "" and Upgrades.isTrack(pinned, config) then
		local cost = buyable(pinned)
		if cost ~= nil then
			return pinned, cost, false
		end
	end
	local best: string?, bestCost: number? = nil, nil
	local anyLocked = false
	for _, track in config.Upgrades.goalOrder do
		local cost = buyable(track)
		if cost ~= nil and (bestCost == nil or cost < bestCost) then
			best, bestCost = track, cost
		end
		anyLocked = anyLocked or Upgrades.isLocked(levelOf(track), open, config)
	end
	return best, bestCost, best == nil and anyLocked
end

-- How many tracks' next level the coins would buy right now.
function Upgrades.affordableCount(levels: { [string]: number }, coins: number, config: any, cabinSearched: boolean?): number
	local count = 0
	for _, track in config.Upgrades.tracks do
		local level = levels[track] or 1
		local cost = Upgrades.costToNext(level, config)
		if cost ~= nil and coins >= cost and not Upgrades.isLocked(level, cabinSearched ~= false, config) then
			count += 1
		end
	end
	return count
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
