--!strict
-- WorldGen: which band a depth is in, and what each cell is made of.

local Config = require("../src/shared/Config")
local WorldGen = require("../src/shared/Logic/WorldGen")
local expect = require("./expect")

local Cells = Config.Cells
local G = Config.Grid

-- Counts each cell type in one band for one seed.
local function bandCounts(seed: number, bandIndex: number): ({ [number]: number }, number)
	local band = Config.Bands[bandIndex]
	local counts: { [number]: number } = {}
	local total = 0
	for z = band.fromZ, band.toZ do
		for y = 0, G.height - 1 do
			for x = 0, G.width - 1 do
				local cell = WorldGen.cellType(seed, x, y, z, Config)
				counts[cell] = (counts[cell] or 0) + 1
				total += 1
			end
		end
	end
	return counts, total
end

local function fraction(counts: { [number]: number }, total: number, cell: number): number
	return (counts[cell] or 0) / total
end

local tests = {}

tests["bandIndexAt finds the band for each depth"] = function()
	expect.equal(WorldGen.bandIndexAt(0, Config), 1, "z=0")
	expect.equal(WorldGen.bandIndexAt(24, Config), 1, "z=24")
	expect.equal(WorldGen.bandIndexAt(25, Config), 2, "z=25")
	expect.equal(WorldGen.bandIndexAt(49, Config), 2, "z=49")
	expect.equal(WorldGen.bandIndexAt(50, Config), 3, "z=50")
	expect.equal(WorldGen.bandIndexAt(79, Config), 3, "z=79")
end

tests["cellType gives the same answer every time"] = function()
	for _, cell in { { 3, 4, 5 }, { 20, 2, 30 }, { 0, 19, 79 } } do
		local a = WorldGen.cellType(777, cell[1], cell[2], cell[3], Config)
		local b = WorldGen.cellType(777, cell[1], cell[2], cell[3], Config)
		expect.equal(a, b, `cell {cell[1]},{cell[2]},{cell[3]}`)
	end
end

tests["tutorial cells are always Frostcopper"] = function()
	for _, seed in { 1, 999 } do
		for _, cell in Config.TutorialOre do
			local got = WorldGen.cellType(seed, cell[1], cell[2], cell[3], Config)
			expect.equal(got, Cells.Frostcopper, `seed {seed} cell {cell[1]},{cell[2]},{cell[3]}`)
		end
	end
end

tests["different seeds make different glaciers"] = function()
	local differs = false
	for z = 0, 9 do
		for y = 0, G.height - 1 do
			for x = 0, G.width - 1 do
				if WorldGen.cellType(1, x, y, z, Config) ~= WorldGen.cellType(2, x, y, z, Config) then
					differs = true
				end
			end
		end
	end
	expect.equal(differs, true, "seeds 1 and 2 differ in z = 0..9")
end

tests["each band only holds its own ice and its own ores"] = function()
	local c1 = bandCounts(4242, 1)
	expect.equal(c1[Cells.BlueIce], nil, "Blue Ice in band 1")
	expect.equal(c1[Cells.DeepIce], nil, "Deep Ice in band 1")
	local c2 = bandCounts(4242, 2)
	expect.equal(c2[Cells.Frostcopper], nil, "Frostcopper in band 2")
	expect.equal(c2[Cells.Snowpack], nil, "Snowpack in band 2")
	expect.equal(c2[Cells.DeepIce], nil, "Deep Ice in band 2")
	local c3 = bandCounts(4242, 3)
	expect.equal(c3[Cells.Frostcopper], nil, "Frostcopper in band 3")
	expect.equal(c3[Cells.Snowpack], nil, "Snowpack in band 3")
	expect.equal(c3[Cells.BlueIce], nil, "Blue Ice in band 3")
	for _, counts in { c1, c2, c3 } do
		expect.equal(counts[Cells.Air], nil, "Air")
	end
end

tests["ore amounts per band land in the designed ranges"] = function()
	local c1, t1 = bandCounts(12345, 1)
	expect.between(fraction(c1, t1, Cells.Frostcopper), 0.04, 0.15, "band 1 Frostcopper")
	expect.between(fraction(c1, t1, Cells.Glimmerite), 0.005, 0.04, "band 1 Glimmerite")
	expect.between(fraction(c1, t1, Cells.Emberstone), 0.0005, 0.01, "band 1 Emberstone")

	local c2, t2 = bandCounts(12345, 2)
	expect.between(fraction(c2, t2, Cells.Glimmerite), 0.04, 0.15, "band 2 Glimmerite")
	expect.between(fraction(c2, t2, Cells.Emberstone), 0.01, 0.06, "band 2 Emberstone")

	local c3, t3 = bandCounts(12345, 3)
	expect.between(fraction(c3, t3, Cells.Glimmerite), 0.04, 0.15, "band 3 Glimmerite")
	expect.between(fraction(c3, t3, Cells.Emberstone), 0.04, 0.15, "band 3 Emberstone")
end

return tests
