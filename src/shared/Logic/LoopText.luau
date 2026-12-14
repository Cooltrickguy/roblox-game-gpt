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
	elseif state == "cabin" then
		return "That's the Supply Cabin. It can't be mined."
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

-- Workbench ------------------------------------------------------------------

function LoopText.upgradeBought(track: string, level: number, effect: string): string
	return `{track} level {level}: {effect}`
end

-- Reasons: "max", "coins" (cost is what the next level costs), "far".
function LoopText.upgradeRefused(reason: string, cost: number): string
	if reason == "max" then
		return "Already at the top level."
	elseif reason == "coins" then
		return `You need {cost} coins for that.`
	elseif reason == "cabin" then
		return "Levels 4 and 5 unlock at the Supply Cabin. Thaw it with a heater, then search it."
	end
	return "Use the Workbench at your own camp."
end

local FORKS = {
	WideSwing = { "Wide Swing", "Each hit also chips the blocks either side." },
	IceBreaker = { "Ice Breaker", "50% more damage in Blue Ice and Deep Ice." },
	BigPack = { "Big Pack", "Your pack holds 50% more ore." },
	OreSense = { "Ore Sense", "Hidden ore close by glows through the ice." },
	ThickCoat = { "Thick Coat", "The cold drains a further 25% slower." },
	SecondWind = { "Second Wind", "Once per trip, warmth refills instead of running out." },
}

function LoopText.forkName(forkId: string): string
	local entry = FORKS[forkId]
	return if entry then entry[1] else forkId
end

function LoopText.forkText(forkId: string): string
	local entry = FORKS[forkId]
	return if entry then entry[2] else ""
end

function LoopText.forkChosen(forkId: string): string
	return `{LoopText.forkName(forkId)} chosen. You can swap it here any time, free.`
end

-- Heaters ---------------------------------------------------------------------

local function heaterCost(config: any): string
	local parts = {}
	for oreId, count in config.Heaters.costBars do
		table.insert(parts, `{count} {oreId} bars`)
	end
	table.sort(parts)
	return `{config.Heaters.costCoins} coins + {table.concat(parts, " + ")}`
end

-- Reasons from Logic/Heaters.placeCheck.
function LoopText.heaterRefused(reason: string, config: any): string
	if reason == "notInClaim" then
		return "Stand in your own tunnels to place a heater."
	elseif reason == "noSupport" then
		return "A heater needs solid ground under it."
	elseif reason == "occupied" then
		return "There's already a heater here."
	elseif reason == "limit" then
		return `Your claim already has {config.Heaters.limit} heaters.`
	end
	return `A heater costs {string.gsub(heaterCost(config), " %+ ", " and ", 1)}.`
end

-- payment from Logic/Heaters.placeCheck: "free", "stock" or "buy".
function LoopText.heaterPlaced(payment: string): string
	if payment == "free" then
		return "Your first heater is free! It warms and thaws the ice around it."
	elseif payment == "stock" then
		return "Heater placed."
	end
	return "Heater built and placed."
end

function LoopText.heaterNotYours(ownerName: string): string
	return `This is {ownerName}'s heater.`
end

function LoopText.heaterPickedUp(): string
	return "Heater picked up. Place it again any time, free."
end

local SPOT_SHORT = {
	notInClaim = "Stand in your tunnel",
	noSupport = "Needs solid ground",
	occupied = "Already a heater here",
}

-- The HUD button that places a heater where you stand. spotReason is why it
-- can't go right here (from Logic/Heaters.placeCheck), or "" / nil if it can.
function LoopText.heaterButton(
	stock: number,
	freeAvailable: boolean,
	placed: number,
	config: any,
	spotReason: string?
): string
	local short = spotReason and SPOT_SHORT[spotReason]
	if short then
		return `Place heater\n{short}`
	elseif stock > 0 then
		return `Place heater\nCarrying {stock}`
	elseif placed >= config.Heaters.limit then
		return `Heaters {placed}/{config.Heaters.limit}`
	elseif freeAvailable then
		return "Place heater\nFree"
	end
	return `Place heater\n{heaterCost(config)}`
end

-- The hub: prompts, signs and markers -----------------------------------------

-- The Great Hearth's prompt, as you see it (each player's own copy).
function LoopText.hearthPrompt(barCount: number, barValue: number): string
	if barCount <= 0 then
		return "Nothing to sell yet"
	end
	return `Sell {bars(barCount)} ({barValue} coins)`
end

-- Your own Forge's prompt: what using it will do. loadable is the ore that
-- fits; packOre is all the ore you carry.
function LoopText.forgePrompt(ready: number, loadable: number, packOre: number): string
	local parts = {}
	if ready > 0 then
		table.insert(parts, `Collect {bars(ready)}`)
	end
	if loadable > 0 then
		table.insert(parts, (if #parts == 0 then "Load" else "load") .. ` {loadable} ore`)
	end
	if #parts > 0 then
		return table.concat(parts, ", ")
	end
	return if packOre > 0 then "Forge full" else "Use Forge"
end

-- Your own Workbench's prompt.
function LoopText.workbenchPrompt(affordable: number): string
	return if affordable > 0 then `Upgrade ({affordable} affordable)` else "Upgrade"
end

-- The sign at the edge of each camp.
function LoopText.campSign(ownerName: string?): string
	if ownerName == nil or ownerName == "" then
		return "Free camp"
	end
	return `{ownerName}'s camp`
end

-- The marker over your camp while you're in town.
function LoopText.campMarker(affordable: number): string
	if affordable <= 0 then
		return "Your camp"
	end
	return `Your camp: {affordable} upgrade{if affordable == 1 then "" else "s"} to buy`
end

-- The board beside the Great Hearth: a title and the loop in four steps.
function LoopText.hearthBoard(): (string, { string })
	return "Great Hearth",
		{
			"1. Mine ore in your glacier",
			"2. Smelt it at your camp's Forge",
			"3. Sell bars here",
			"4. Upgrade at your camp's Workbench",
		}
end

-- Exploring: the Supply Cabin and depth milestones ------------------------------

-- The goal once only the cabin's levels are left. state defaults to "frozen".
function LoopText.cabinGoal(depth: number, state: string?): string
	if state == "thawed" then
		return `Next: search the Supply Cabin (depth {depth})`
	end
	return `Next: thaw the Supply Cabin (depth {depth})`
end

-- The sign floating over the cabin.
function LoopText.cabinSign(state: string): string
	if state == "searched" then
		return "Supply Cabin\nSearched"
	elseif state == "thawed" then
		return "Supply Cabin\nThawed! Search it."
	end
	return "Supply Cabin\nFrozen. Place a heater nearby to thaw it."
end

function LoopText.cabinThawed(): string
	return "The Supply Cabin is thawing! Go and search it."
end

function LoopText.cabinSearched(coins: number): string
	return `You searched the Supply Cabin: +{coins} coins. Upgrade levels 4 and 5 are open!`
end

function LoopText.cabinMarker(): string
	return "Search the cabin"
end

-- The HUD marker on a frozen cabin, once it matters (Logic/Explore.markerKind).
function LoopText.cabinFindMarker(): string
	return "Supply Cabin"
end

function LoopText.cabinNotYours(ownerName: string): string
	return `This is {ownerName}'s Supply Cabin. Yours is in your own claim.`
end

-- A Workbench Buy button for a level that waits for the cabin.
function LoopText.lockedButton(): string
	return "Needs cabin"
end

-- The Workbench's line about the cabin.
function LoopText.cabinStatus(state: string, depth: number): string
	if state == "searched" then
		return "Supply Cabin: searched. Levels 4 and 5 are open."
	elseif state == "thawed" then
		return `Supply Cabin (depth {depth}): thawed. Search it to open levels 4 and 5.`
	end
	return `Supply Cabin (depth {depth}): frozen. Thaw it with a heater, then search it to open levels 4 and 5.`
end

-- The first time you reach a deeper band. reward is "heater" or "coins".
function LoopText.milestone(bandName: string, reward: string, coins: number): string
	if reward == "heater" then
		return `You reached {bandName}! Here's a free heater for the cold ahead.`
	end
	return `You reached {bandName}! +{coins} coins (you're at the heater limit).`
end

-- Goals ------------------------------------------------------------------------

-- Under the coins: the upgrade you're saving for (Logic/Upgrades.nextGoal).
function LoopText.goalLine(track: string?, nextLevel: number, coins: number, cost: number): string
	if track == nil then
		return "Every upgrade bought!"
	elseif coins >= cost then
		return `Next: {track} level {nextLevel} · ready to buy`
	end
	return `Next: {track} level {nextLevel} · {coins}/{cost}`
end

-- Added to the sell tally: how close the goal is now.
function LoopText.goalAfterSale(track: string?, nextLevel: number, coins: number, cost: number): string?
	if track == nil then
		return nil
	elseif coins >= cost then
		return `You can buy {track} level {nextLevel} at your Workbench!`
	end
	return `{cost - coins} more coins for {track} level {nextLevel}.`
end

function LoopText.goalSet(track: string, nextLevel: number): string
	return `Goal set: {track} level {nextLevel}.`
end

function LoopText.goalCleared(): string
	return "Goal cleared. Showing the cheapest upgrade."
end

-- The Workbench row's goal toggle.
function LoopText.goalButton(isGoal: boolean): string
	return if isGoal then "Your goal" else "Set as goal"
end

-- Warmth -----------------------------------------------------------------------

-- Under the warmth bar: which warm zone you're in, or how long the cold allows.
function LoopText.warmthLine(zoneKind: string?, secondsLeft: number?): string
	if zoneKind ~= nil then
		return `Warm: {string.lower(zoneKind)}`
	elseif secondsLeft == nil then
		return "Cold"
	end
	return `Cold: {LoopText.duration(secondsLeft)} left`
end

function LoopText.coldWarning(): string
	return "Getting cold! Head back to camp or a heater."
end

function LoopText.secondWind(): string
	return "Second Wind! Warmth refilled once. Head somewhere warm."
end

function LoopText.packFull(): string
	return "Pack full. Load your Forge at camp."
end

-- The popup when an ore block breaks.
function LoopText.orePickup(oreId: string, collected: boolean): string
	return if collected then `+1 {oreId}` else `Pack full: {oreId} lost`
end

return LoopText
