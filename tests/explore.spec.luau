--!strict
-- Explore: the Supply Cabin (a frozen landmark in every claim) and the
-- rewards for reaching each new depth band.

local Config = require("../src/shared/Config")
local Explore = require("../src/shared/Logic/Explore")
local Heaters = require("../src/shared/Logic/Heaters")
local WorldGen = require("../src/shared/Logic/WorldGen")
local Mining = require("../src/shared/Logic/Mining")
local expect = require("./expect")

local tests = {}
local G = Config.Grid
local C = Config.Cabin

local function index(x: number, y: number, z: number): number
	return x + y * G.width + z * G.width * G.height + 1
end

tests["the cabin sits in Snowpack, straight in from the camp, on the floor"] = function()
	expect.equal(C.minCell[2], 0, "on the floor")
	expect.truthy(C.maxCell[3] <= Config.Bands[1].toZ, "inside Snowpack")
	expect.truthy(C.minCell[3] > Config.Camp.warmDepthBlocks + Config.Heaters.radiusBlocks, "the camp's warmth can't reach it")
	local middle = G.width / 2
	expect.truthy(C.minCell[1] < middle and C.maxCell[1] >= middle, "straight in from the camp")
	expect.truthy(C.maxCell[1] < G.width and C.maxCell[2] < G.height, "inside the grid")
end

tests["cabin cells are the cabin in every claim, and can't be mined"] = function()
	for _, seed in { 1, 99, 12345 } do
		expect.equal(WorldGen.cellType(seed, C.minCell[1], C.minCell[2], C.minCell[3], Config), Config.Cells.Cabin)
		expect.equal(WorldGen.cellType(seed, C.maxCell[1], C.maxCell[2], C.maxCell[3], Config), Config.Cells.Cabin)
	end
	expect.truthy(WorldGen.cellType(1, C.minCell[1] - 1, 0, C.minCell[3], Config) ~= Config.Cells.Cabin, "next to it is ice or ore")
	expect.equal(Mining.hardnessOf(Config.Cells.Cabin, C.minCell[3], Config), nil, "unbreakable")
	expect.truthy(Explore.isCabinCell(C.minCell[1], 0, C.minCell[3], Config), "isCabinCell")
	expect.truthy(not Explore.isCabinCell(0, 0, 0, Config), "the face is not")
end

tests["the cabin's cells are listed once each"] = function()
	local cells = Explore.cabinCells(G, Config)
	local size = (C.maxCell[1] - C.minCell[1] + 1) * (C.maxCell[2] - C.minCell[2] + 1) * (C.maxCell[3] - C.minCell[3] + 1)
	expect.equal(#cells, size, "count")
	expect.truthy(table.find(cells, index(C.minCell[1], C.minCell[2], C.minCell[3])) ~= nil, "first corner")
	expect.truthy(table.find(cells, index(C.maxCell[1], C.maxCell[2], C.maxCell[3])) ~= nil, "far corner")
end

tests["a heater near the cabin thaws it, the same way heaters thaw ice"] = function()
	local x = C.minCell[1]
	local front = C.maxCell[3] + 1 -- the cell just on the camp side
	expect.truthy(not Explore.cabinReached(G, {}, Config), "no heaters")
	expect.truthy(Explore.cabinReached(G, { index(x, 0, front) }, Config), "right in front")
	local near = C.maxCell[3] + Config.Heaters.radiusBlocks
	expect.truthy(Explore.cabinReached(G, { index(x, 0, near) }, Config), "at the edge of the warmth")
	expect.truthy(not Explore.cabinReached(G, { index(x, 0, near + 1) }, Config), "one block too far")
	-- Agrees with Logic/Heaters.
	local heaters = { index(x, 0, near) }
	expect.truthy(Heaters.isThawed(G, index(x, 0, C.maxCell[3]), heaters, Config), "Heaters agrees")
end

tests["levels 4 and 5 open once the cabin is searched"] = function()
	expect.truthy(Explore.levelOpen(2, "frozen", Config), "level 2 is always open")
	expect.truthy(Explore.levelOpen(3, "thawed", Config), "level 3 is always open")
	expect.truthy(not Explore.levelOpen(4, "frozen", Config), "level 4 needs the cabin")
	expect.truthy(not Explore.levelOpen(5, "thawed", Config), "thawed is not enough: search it")
	expect.truthy(Explore.levelOpen(5, "searched", Config), "searched")
end

tests["each new depth band is rewarded once, even several at a time"] = function()
	expect.equal(#Explore.bandsToReward(1, 1), 0, "still in Snowpack")
	local blue = Explore.bandsToReward(1, 2)
	expect.equal(#blue, 1, "Blue Ice")
	expect.equal(blue[1], 2, "band 2")
	local both = Explore.bandsToReward(1, 3)
	expect.equal(#both, 2, "an old save that's already deep gets both")
	expect.equal(#Explore.bandsToReward(3, 3), 0, "already rewarded")
end

tests["the HUD points to the cabin once it matters"] = function()
	local hint = Config.Cabin.hintDepth
	expect.equal(Explore.markerKind("frozen", 0, false, Config), nil, "a new player isn't distracted")
	expect.equal(Explore.markerKind("frozen", hint, false, Config), "find", "halfway there")
	expect.equal(Explore.markerKind("frozen", 0, true, Config), "find", "the goal needs the cabin")
	expect.equal(Explore.markerKind("thawed", 0, false, Config), "search", "thawed: go and search it")
	expect.equal(Explore.markerKind("searched", 60, true, Config), nil, "done")
end

tests["a depth reward is a heater, or coins at the heater limit"] = function()
	expect.equal(Explore.milestoneReward(0, 0, Config), "heater")
	expect.equal(Explore.milestoneReward(5, 2, Config), "heater", "7 of 8")
	expect.equal(Explore.milestoneReward(6, 2, Config), "coins", "8 of 8: placed and carried count")
end

return tests
