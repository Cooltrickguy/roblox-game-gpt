--!strict
-- Index maths for a claim's block grid.
--
-- Cells are addressed by 0-based (x, y, z): x across the face, y up, z into
-- the glacier. They are stored by a flat 1-based index:
--     index = x + y*width + z*width*height + 1
--
-- Only "exposed" cells get a physical part: solid cells touching air. That
-- keeps a 38,400-cell claim down to a few hundred parts.
--
-- Pure logic: no requires and no Roblox globals, so Lune can test it.

export type Dims = { width: number, height: number, depth: number }

local Grid = {}

Grid.NEIGHBORS = {
	{ 1, 0, 0 },
	{ -1, 0, 0 },
	{ 0, 1, 0 },
	{ 0, -1, 0 },
	{ 0, 0, 1 },
	{ 0, 0, -1 },
}

function Grid.count(dims: Dims): number
	return dims.width * dims.height * dims.depth
end

function Grid.index(dims: Dims, x: number, y: number, z: number): number
	return x + y * dims.width + z * dims.width * dims.height + 1
end

function Grid.coords(dims: Dims, index: number): (number, number, number)
	local n = index - 1
	local layer = dims.width * dims.height
	local z = n // layer
	local rest = n % layer
	return rest % dims.width, rest // dims.width, z
end

function Grid.inBounds(dims: Dims, x: number, y: number, z: number): boolean
	return x >= 0 and x < dims.width and y >= 0 and y < dims.height and z >= 0 and z < dims.depth
end

function Grid.neighborIndices(dims: Dims, index: number): { number }
	local x, y, z = Grid.coords(dims, index)
	local result = {}
	for _, offset in Grid.NEIGHBORS do
		local nx, ny, nz = x + offset[1], y + offset[2], z + offset[3]
		if Grid.inBounds(dims, nx, ny, nz) then
			table.insert(result, Grid.index(dims, nx, ny, nz))
		end
	end
	return result
end

-- The solid cells that need a part when a claim is built: every face cell
-- (z = 0) that isn't mined, plus every unmined neighbour of a mined cell.
function Grid.initialExposed(dims: Dims, mined: { [number]: true }): { [number]: true }
	local exposed: { [number]: true } = {}

	for y = 0, dims.height - 1 do
		for x = 0, dims.width - 1 do
			local index = Grid.index(dims, x, y, 0)
			if not mined[index] then
				exposed[index] = true
			end
		end
	end

	for minedIndex in mined do
		for _, neighbor in Grid.neighborIndices(dims, minedIndex) do
			if not mined[neighbor] then
				exposed[neighbor] = true
			end
		end
	end

	return exposed
end

return Grid
