--!strict
-- Mining: how hard each block is and how many swings it takes.

local Config = require("../src/shared/Config")
local Mining = require("../src/shared/Logic/Mining")
local expect = require("./expect")

local Cells = Config.Cells

local tests = {}

tests["hardness is the band's hardness, plus a bonus for ore"] = function()
	expect.equal(Mining.hardnessOf(Cells.Snowpack, 0, Config), 3, "Snowpack")
	expect.equal(Mining.hardnessOf(Cells.Frostcopper, 0, Config), 5, "Frostcopper in Snowpack")
	expect.equal(Mining.hardnessOf(Cells.Emberstone, 60, Config), 12, "Emberstone in Deep Ice")
end

tests["air has no hardness"] = function()
	expect.equal(Mining.hardnessOf(Cells.Air, 0, Config), nil)
	expect.equal(Mining.hitsToBreak(Cells.Air, 0, 1, false, Config), nil)
end

tests["hits to break scale with hardness and pick level"] = function()
	expect.equal(Mining.hitsToBreak(Cells.Snowpack, 0, 1, false, Config), 3, "Snowpack, pick 1")
	expect.equal(Mining.hitsToBreak(Cells.BlueIce, 30, 1, false, Config), 6, "Blue Ice, pick 1")
	expect.equal(Mining.hitsToBreak(Cells.DeepIce, 60, 5, false, Config), 3, "Deep Ice, pick 5")
end

tests["thawed blocks take fewer hits, never fewer than one"] = function()
	expect.equal(Mining.hitsToBreak(Cells.Snowpack, 0, 1, true, Config), 2, "pick 1")
	expect.equal(Mining.hitsToBreak(Cells.Snowpack, 0, 5, true, Config), 1, "pick 5")
end

tests["oreOf names the ore, or nil for plain ice"] = function()
	expect.equal(Mining.oreOf(Cells.Glimmerite, Config), "Glimmerite")
	expect.equal(Mining.oreOf(Cells.Frostcopper, Config), "Frostcopper")
	expect.equal(Mining.oreOf(Cells.Snowpack, Config), nil)
	expect.equal(Mining.oreOf(Cells.Air, Config), nil)
end

return tests
