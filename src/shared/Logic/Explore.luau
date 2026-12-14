--!strict
-- Exploring deeper: the Supply Cabin and the rewards for each new depth band.
--
-- The Supply Cabin is a frozen landmark at the same spot in every claim
-- (Config.Cabin). Its cells can't be mined. When a heater's warmth reaches any
-- of them (the same ball as Logic/Heaters.isThawed) it thaws; searching it
-- once pays coins and opens upgrade levels 4 and 5. Its state is "frozen",
-- "thawed" or "searched".
--
-- The first time you reach each deeper band you get a free heater, or coins if
-- you're already at the heater limit.
--
-- Pure logic: no requires and no Roblox globals, so Lune can test it.

export type Dims = { width: number, height: number, depth: number }

local Explore = {}

-- Flat index = x + y*width + z*width*height + 1 (the same as Logic/Grid).
local function coords(dims: Dims, index: number): (number, number, number)
	local i = index - 1
	local layer = dims.width * dims.height
	return i % dims.width, (i % layer) // dims.width, i // layer
end

function Explore.isCabinCell(x: number, y: number, z: number, config: any): boolean
	local lo, hi = config.Cabin.minCell, config.Cabin.maxCell
	return x >= lo[1] and x <= hi[1] and y >= lo[2] and y <= hi[2] and z >= lo[3] and z <= hi[3]
end

function Explore.cabinCells(dims: Dims, config: any): { number }
	local lo, hi = config.Cabin.minCell, config.Cabin.maxCell
	local cells = {}
	for z = lo[3], hi[3] do
		for y = lo[2], hi[2] do
			for x = lo[1], hi[1] do
				table.insert(cells, x + y * dims.width + z * dims.width * dims.height + 1)
			end
		end
	end
	return cells
end

-- Whether any heater's warmth reaches any cabin cell.
function Explore.cabinReached(dims: Dims, heaters: { number }, config: any): boolean
	local r2 = config.Heaters.radiusBlocks ^ 2
	local lo, hi = config.Cabin.minCell, config.Cabin.maxCell
	for _, heater in heaters do
		local hx, hy, hz = coords(dims, heater)
		-- The nearest cabin cell to the heater, per axis.
		local dx = hx - math.clamp(hx, lo[1], hi[1])
		local dy = hy - math.clamp(hy, lo[2], hi[2])
		local dz = hz - math.clamp(hz, lo[3], hi[3])
		if dx * dx + dy * dy + dz * dz <= r2 then
			return true
		end
	end
	return false
end

-- Whether an upgrade level can be bought, given the cabin's state.
function Explore.levelOpen(level: number, cabinState: string, config: any): boolean
	return level < config.Cabin.unlocksFromLevel or cabinState == "searched"
end

-- The bands to reward now: every band after `rewardedUpTo`, up to the deepest
-- band reached (an old save that's already deep gets each one).
function Explore.bandsToReward(rewardedUpTo: number, deepestBand: number): { number }
	local bands = {}
	for band = rewardedUpTo + 1, deepestBand do
		table.insert(bands, band)
	end
	return bands
end

-- What the HUD marker on the cabin should say: "find" while it's frozen and
-- the player has dug to Config.Cabin.hintDepth or their goal needs it,
-- "search" while it's thawed, nil otherwise.
function Explore.markerKind(cabinState: string, deepest: number, needsCabin: boolean, config: any): string?
	if cabinState == "thawed" then
		return "search"
	elseif cabinState == "frozen" and (needsCabin or deepest >= config.Cabin.hintDepth) then
		return "find"
	end
	return nil
end

-- "heater" while there's room under the limit (placed plus carried), else "coins".
function Explore.milestoneReward(placed: number, stock: number, config: any): string
	return if placed + stock < config.Heaters.limit then "heater" else "coins"
end

return Explore
