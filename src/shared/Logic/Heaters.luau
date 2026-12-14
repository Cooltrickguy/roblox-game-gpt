--!strict
-- Heaters: placeable fires inside your own claim. Each warms and thaws every
-- cell within Config.Heaters.radiusBlocks (a ball, measured between cell
-- centres). The first is free; picked-up heaters are carried and placed again
-- for free; buying one costs coins and Emberstone bars.
--
-- Pure logic: no requires and no Roblox globals, so Lune can test it.

export type Dims = { width: number, height: number, depth: number }
export type Spot = {
	inOwnClaim: boolean, -- the cell is inside the player's own dig grid
	supported: boolean, -- a block or the floor is under the cell
	occupied: boolean, -- a heater is already there
	placed: number, -- heaters placed in the claim
	stock: number, -- heaters carried (picked up, not placed)
	freeAvailable: boolean, -- the first heater hasn't been taken yet
	coins: number,
	bars: { [string]: number },
}

local Heaters = {}

-- Flat index = x + y*width + z*width*height + 1 (the same as Logic/Grid).
local function coords(dims: Dims, index: number): (number, number, number)
	local i = index - 1
	local layer = dims.width * dims.height
	local z = i // layer
	local y = (i % layer) // dims.width
	return i % dims.width, y, z
end

local function canAfford(spot: Spot, config: any): boolean
	if spot.coins < config.Heaters.costCoins then
		return false
	end
	for oreId, count in config.Heaters.costBars do
		if (spot.bars[oreId] or 0) < count then
			return false
		end
	end
	return true
end

-- Whether a heater can go here. On success also says how it's paid for:
-- "stock" (a carried heater), "free" (the first one) or "buy".
-- Reasons: "notInClaim", "noSupport", "occupied", "limit", "cost".
function Heaters.placeCheck(spot: Spot, config: any): (boolean, string?, string?)
	if not spot.inOwnClaim then
		return false, "notInClaim", nil
	elseif not spot.supported then
		return false, "noSupport", nil
	elseif spot.occupied then
		return false, "occupied", nil
	elseif spot.stock > 0 then
		return true, nil, "stock"
	elseif spot.placed >= config.Heaters.limit then
		return false, "limit", nil
	elseif spot.freeAvailable then
		return true, nil, "free"
	elseif not canAfford(spot, config) then
		return false, "cost", nil
	end
	return true, nil, "buy"
end

local function within(dims: Dims, a: number, b: number, radius: number): boolean
	local ax, ay, az = coords(dims, a)
	local bx, by, bz = coords(dims, b)
	local dx, dy, dz = ax - bx, ay - by, az - bz
	return dx * dx + dy * dy + dz * dz <= radius * radius
end

function Heaters.isThawed(dims: Dims, index: number, heaters: { number }, config: any): boolean
	local radius = config.Heaters.radiusBlocks
	for _, heater in heaters do
		if within(dims, index, heater, radius) then
			return true
		end
	end
	return false
end

-- Whether a cell on the outer face (z = 0) glows: some heater, however deep,
-- is within the radius of it across and up (depth ignored). This is how the
-- town sees each claim's warm tunnels grow.
function Heaters.faceGlow(dims: Dims, index: number, heaters: { number }, config: any): boolean
	local x, y, z = coords(dims, index)
	if z ~= 0 then
		return false
	end
	local r = config.Heaters.radiusBlocks
	for _, heater in heaters do
		local hx, hy = coords(dims, heater)
		local dx, dy = x - hx, y - hy
		if dx * dx + dy * dy <= r * r then
			return true
		end
	end
	return false
end

-- The face cells a heater lights (to re-colour on place/pick up).
function Heaters.faceCellsNear(dims: Dims, index: number, config: any): { number }
	local r = config.Heaters.radiusBlocks
	local cx, cy = coords(dims, index)
	local cells = {}
	for y = math.max(0, cy - r), math.min(dims.height - 1, cy + r) do
		for x = math.max(0, cx - r), math.min(dims.width - 1, cx + r) do
			local dx, dy = x - cx, y - cy
			if dx * dx + dy * dy <= r * r then
				table.insert(cells, x + y * dims.width + 1)
			end
		end
	end
	return cells
end

-- Every in-bounds cell within the radius of `index` (to re-colour on place/pick up).
function Heaters.cellsNear(dims: Dims, index: number, config: any): { number }
	local r = config.Heaters.radiusBlocks
	local cx, cy, cz = coords(dims, index)
	local cells = {}
	for z = math.max(0, cz - r), math.min(dims.depth - 1, cz + r) do
		for y = math.max(0, cy - r), math.min(dims.height - 1, cy + r) do
			for x = math.max(0, cx - r), math.min(dims.width - 1, cx + r) do
				local dx, dy, dz = x - cx, y - cy, z - cz
				if dx * dx + dy * dy + dz * dz <= r * r then
					table.insert(cells, x + y * dims.width + z * dims.width * dims.height + 1)
				end
			end
		end
	end
	return cells
end

return Heaters
