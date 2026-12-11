--!strict
-- Grid: flat-index maths, neighbours and which solid cells need a part.

local Config = require("../src/shared/Config")
local Grid = require("../src/shared/Logic/Grid")
local expect = require("./expect")

local dims = Config.Grid

local function i(x: number, y: number, z: number): number
	return Grid.index(dims, x, y, z)
end

local function size(set: { [number]: true }): number
	local n = 0
	for _ in set do
		n += 1
	end
	return n
end

local tests = {}

tests["count is width × height × depth"] = function()
	expect.equal(Grid.count(dims), 38400)
end

tests["index runs x first, then y, then z, starting at 1"] = function()
	expect.equal(i(0, 0, 0), 1)
	expect.equal(i(23, 19, 79), 38400)
	expect.equal(i(1, 0, 0), 2)
	expect.equal(i(0, 1, 0), 25)
	expect.equal(i(0, 0, 1), 481)
end

tests["coords reverses index"] = function()
	local x, y, z = Grid.coords(dims, i(7, 13, 42))
	expect.equal(x, 7, "x")
	expect.equal(y, 13, "y")
	expect.equal(z, 42, "z")
	local x2, y2, z2 = Grid.coords(dims, 38400)
	expect.equal(x2, 23, "last x")
	expect.equal(y2, 19, "last y")
	expect.equal(z2, 79, "last z")
end

tests["inBounds accepts the corners and rejects one step outside"] = function()
	expect.equal(Grid.inBounds(dims, 0, 0, 0), true)
	expect.equal(Grid.inBounds(dims, 23, 19, 79), true)
	expect.equal(Grid.inBounds(dims, -1, 0, 0), false)
	expect.equal(Grid.inBounds(dims, 24, 0, 0), false)
	expect.equal(Grid.inBounds(dims, 0, 20, 0), false)
	expect.equal(Grid.inBounds(dims, 0, 0, 80), false)
end

tests["NEIGHBORS holds the six face-adjacent offsets"] = function()
	expect.equal(#Grid.NEIGHBORS, 6, "count")
	local seen = {}
	for _, offset in Grid.NEIGHBORS do
		local nonZero = 0
		for axis = 1, 3 do
			if offset[axis] ~= 0 then
				nonZero += 1
				expect.equal(math.abs(offset[axis]), 1, "step size")
			end
		end
		expect.equal(nonZero, 1, "one axis per offset")
		local key = `{offset[1]},{offset[2]},{offset[3]}`
		expect.equal(seen[key], nil, `duplicate offset {key}`)
		seen[key] = true
	end
end

tests["neighborIndices keeps only in-bounds neighbours"] = function()
	expect.equal(#Grid.neighborIndices(dims, i(0, 0, 0)), 3, "corner")
	expect.equal(#Grid.neighborIndices(dims, i(5, 5, 5)), 6, "middle")
	local found = {}
	for _, n in Grid.neighborIndices(dims, i(5, 5, 5)) do
		found[n] = true
	end
	expect.truthy(found[i(4, 5, 5)] and found[i(6, 5, 5)], "x neighbours")
	expect.truthy(found[i(5, 4, 5)] and found[i(5, 6, 5)], "y neighbours")
	expect.truthy(found[i(5, 5, 4)] and found[i(5, 5, 6)], "z neighbours")
end

tests["a fresh claim exposes exactly the 480 face cells"] = function()
	local exposed = Grid.initialExposed(dims, {})
	expect.equal(size(exposed), 480, "count")
	for index in exposed do
		local _, _, z = Grid.coords(dims, index)
		expect.equal(z, 0, "z of exposed cell")
	end
end

tests["mining one face cell exposes the cell behind it"] = function()
	local exposed = Grid.initialExposed(dims, { [i(5, 5, 0)] = true })
	expect.equal(size(exposed), 480, "count")
	expect.truthy(exposed[i(5, 5, 1)], "cell behind")
	expect.equal(exposed[i(5, 5, 0)], nil, "mined cell")
end

tests["a two-deep tunnel exposes its walls and the cell at its end"] = function()
	-- 479 unmined face cells + 5 new neighbours of (5,5,1) = 484.
	local exposed = Grid.initialExposed(dims, { [i(5, 5, 0)] = true, [i(5, 5, 1)] = true })
	expect.equal(size(exposed), 484, "count")
	expect.truthy(exposed[i(5, 5, 2)], "end of tunnel")
	expect.truthy(exposed[i(4, 5, 1)], "left wall")
	expect.truthy(exposed[i(6, 5, 1)], "right wall")
	expect.truthy(exposed[i(5, 4, 1)], "floor")
	expect.truthy(exposed[i(5, 6, 1)], "ceiling")
	expect.equal(exposed[i(5, 5, 1)], nil, "mined cell")
end

return tests
