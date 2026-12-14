--!strict
-- A camp Forge: ore waits in its queue and smelts, one at a time, into bars.
-- Finished bars wait in `ready` until the owner collects them.
--
-- A forge is { queue = { ore → count }, ready = { ore → count }, progress = seconds
-- spent on the ore being smelted now }. Functions change it in place; the
-- server owns the only real copy (it is saved with the player's data).
--
-- Pure logic: no requires and no Roblox globals, so Lune can test it.

export type OreCounts = { [string]: number }
export type ForgeData = { queue: OreCounts, ready: OreCounts, progress: number }

local Forge = {}

local function total(counts: OreCounts): number
	local n = 0
	for _, count in counts do
		n += count
	end
	return n
end

function Forge.queued(forge: ForgeData): number
	return total(forge.queue)
end

function Forge.readyCount(forge: ForgeData): number
	return total(forge.ready)
end

-- Moves ore from the pack into the queue, in `order` (rarest first), until the
-- queue holds `capacity`. Ore that doesn't fit stays in the pack.
-- Returns how many of each ore moved, and the total.
function Forge.load(forge: ForgeData, pack: OreCounts, capacity: number, order: { string }): (OreCounts, number)
	local loaded: OreCounts = {}
	local space = math.max(0, capacity - Forge.queued(forge))
	local moved = 0
	for _, oreId in order do
		local take = math.clamp(pack[oreId] or 0, 0, space - moved)
		loaded[oreId] = take
		if take > 0 then
			pack[oreId] -= take
			forge.queue[oreId] = (forge.queue[oreId] or 0) + take
			moved += take
		end
	end
	return loaded, moved
end

local function nextOre(forge: ForgeData, order: { string }): string?
	for _, oreId in order do
		if (forge.queue[oreId] or 0) > 0 then
			return oreId
		end
	end
	return nil
end

-- Spends dt seconds smelting. Each secondsPerOre turns one queued ore (rarest
-- first) into a ready bar. Returns how many bars were made.
function Forge.step(forge: ForgeData, dt: number, secondsPerOre: number, order: { string }): number
	if not (dt > 0) then
		return 0
	end
	if Forge.queued(forge) == 0 then
		forge.progress = 0
		return 0
	end
	forge.progress += dt
	local made = 0
	while forge.progress >= secondsPerOre do
		local oreId = nextOre(forge, order)
		if oreId == nil then
			break
		end
		forge.queue[oreId] -= 1
		forge.ready[oreId] = (forge.ready[oreId] or 0) + 1
		forge.progress -= secondsPerOre
		made += 1
	end
	if Forge.queued(forge) == 0 then
		forge.progress = 0
	end
	return made
end

-- Moves every ready bar into `into` (the bars the player carries).
-- Returns how many of each were collected, and the total.
function Forge.collect(forge: ForgeData, into: OreCounts): (OreCounts, number)
	local collected: OreCounts = {}
	local n = 0
	for oreId, count in forge.ready do
		collected[oreId] = count
		if count > 0 then
			into[oreId] = (into[oreId] or 0) + count
			n += count
		end
		forge.ready[oreId] = 0
	end
	return collected, n
end

-- Seconds until everything queued has smelted.
function Forge.secondsLeft(forge: ForgeData, secondsPerOre: number): number
	return math.max(0, Forge.queued(forge) * secondsPerOre - forge.progress)
end

return Forge
