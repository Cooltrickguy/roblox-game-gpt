--!strict
-- The short messages that tell a player what just happened in the
-- mine → Forge → Great Hearth loop, and what to do next.
--
-- Each message function returns (text, kind). kind picks the colour:
--   "good" something worked, "warn" something needs attention, "info" a nudge.
--
-- Pure logic: no requires and no Roblox globals, so Lune can test it.

export type Kind = "good" | "warn" | "info"
export type ForgeReport = {
	collected: number, -- bars just collected
	loaded: number, -- ore just loaded
	leftInPack: number, -- ore that didn't fit in the Forge
	queued: number, -- ore in the Forge now
	secondsLeft: number, -- until it has all smelted
}

local LoopText = {}

function LoopText.duration(seconds: number): string
	local s = math.max(0, math.ceil(seconds - 1e-6))
	if s < 60 then
		return `{s}s`
	end
	return string.format("%dm %02ds", math.floor(s / 60), s % 60)
end

local function bars(n: number): string
	return if n == 1 then "1 bar" else `{n} bars`
end

-- After the owner uses their Forge (collect finished bars, then load ore).
function LoopText.forgeUse(r: ForgeReport): (string, Kind)
	local time = LoopText.duration(r.secondsLeft)
	local parts = {}
	local kind: Kind = "info"
	if r.collected > 0 then
		table.insert(parts, `Collected {bars(r.collected)}.`)
		kind = "good"
	end
	if r.loaded > 0 then
		if r.collected > 0 then
			table.insert(parts, `Loaded {r.loaded} ore, about {time}.`)
		elseif r.leftInPack > 0 then
			table.insert(parts, `Loaded {r.loaded} ore.`)
		else
			table.insert(parts, `Loaded {r.loaded} ore. Smelting, about {time}.`)
		end
		kind = "good"
	end
	if r.leftInPack > 0 then
		table.insert(parts, `Forge full: {r.leftInPack} ore stayed in your pack.`)
		if r.loaded == 0 then
			table.insert(parts, `{time} left.`)
		end
		kind = "warn"
	end
	if #parts == 0 then
		if r.queued > 0 then
			return `Still smelting {r.queued} ore, {time} left.`, "info"
		end
		return "Your Forge is empty. Bring ore from the glacier.", "info"
	end
	if r.collected > 0 and r.loaded == 0 and r.leftInPack == 0 then
		table.insert(parts, if r.collected == 1 then "Sell it at the Great Hearth." else "Sell them at the Great Hearth.")
	end
	return table.concat(parts, " "), kind
end

-- At the Great Hearth with no bars to sell. Returns nil when there are bars.
function LoopText.sellHint(barCount: number, packCount: number): (string?, Kind)
	if barCount > 0 then
		return nil, "info"
	end
	if packCount > 0 then
		return "Smelt your ore at your camp Forge first.", "warn"
	end
	return "Nothing to sell yet. Mine ore, smelt it at your Forge, then sell bars here.", "info"
end

-- The status line on a Forge's sign.
function LoopText.forgeSign(queued: number, ready: number, secondsLeft: number): string
	local lines = {}
	if queued > 0 then
		table.insert(lines, `Smelting {queued} ore, {LoopText.duration(secondsLeft)} left`)
	end
	if ready > 0 then
		table.insert(lines, `{bars(ready)} ready`)
	end
	if #lines == 0 then
		return "Empty. Bring ore."
	end
	return table.concat(lines, "\n")
end

-- Why a swing at the aimed block won't work (or won't pay). nil when it's fine.
--   "tooFar"   the block is out of reach
--   "notYours" the block is in someone else's claim
--   "fullOre"  the block holds ore but the pack is full
function LoopText.miningHint(state: string, ownerName: string?): string?
	if state == "tooFar" then
		return "Too far. Step closer."
	elseif state == "notYours" then
		return `This is {ownerName or "someone else"}'s claim. Mine in your own.`
	elseif state == "fullOre" then
		return "Pack full. This ore will be lost."
	end
	return nil
end

-- Using a Forge that isn't yours. ownerName is nil when the camp is free.
function LoopText.forgeNotYours(ownerName: string?): string
	if ownerName then
		return `This is {ownerName}'s Forge. Yours is at your own camp.`
	end
	return "This camp is free. Your Forge is at your own camp."
end

-- HUD: the bars you carry and what they'll sell for.
function LoopText.barsLine(count: number, value: number): string
	if count <= 0 then
		return "Bars 0"
	end
	return `Bars {count} · worth {value}`
end

-- HUD: what your Forge is doing, so you know when to head back.
function LoopText.forgeLine(queued: number, ready: number, secondsLeft: number): string
	if ready > 0 and queued > 0 then
		return `Forge: {ready} ready, {queued} ore left`
	elseif ready > 0 then
		return `Forge: {bars(ready)} ready`
	elseif queued > 0 then
		return `Forge: {queued} ore, {LoopText.duration(secondsLeft)}`
	end
	return "Forge empty"
end

-- On-screen markers over the Forge and the Great Hearth.
function LoopText.forgeMarker(ready: number, packFull: boolean): string
	if ready > 0 then
		return `Forge: {bars(ready)} ready`
	end
	return if packFull then "Forge: load ore" else "Forge"
end

function LoopText.hearthMarker(barCount: number): string
	return `Sell {bars(barCount)}`
end

function LoopText.packFull(): string
	return "Pack full. Load your Forge at camp."
end

-- The popup when an ore block breaks.
function LoopText.orePickup(oreId: string, collected: boolean): string
	return if collected then `+1 {oreId}` else `Pack full: {oreId} lost`
end

return LoopText
