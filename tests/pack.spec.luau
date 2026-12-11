--!strict
-- Pack: carrying ore, selling it, and losing half in a blackout.

local Config = require("../src/shared/Config")
local Pack = require("../src/shared/Logic/Pack")
local expect = require("./expect")

local tests = {}

tests["count adds up every ore"] = function()
	expect.equal(Pack.count({ Frostcopper = 2, Glimmerite = 3, Emberstone = 0 }), 5)
end

tests["add fills up to capacity and reports how many fit"] = function()
	local pack = { Frostcopper = 19, Glimmerite = 0, Emberstone = 0 }
	expect.equal(Pack.add(pack, "Glimmerite", 3, 20), 1, "added")
	expect.equal(Pack.count(pack), 20, "count after")
	expect.equal(pack.Glimmerite, 1, "Glimmerite after")
end

tests["add to a full pack adds nothing"] = function()
	local pack = { Frostcopper = 20, Glimmerite = 0, Emberstone = 0 }
	expect.equal(Pack.add(pack, "Frostcopper", 1, 20), 0, "added")
	expect.equal(pack.Frostcopper, 20, "unchanged")
end

tests["sellSummary prices each ore in display order and skips empty ones"] = function()
	local summary = Pack.sellSummary({ Frostcopper = 12, Glimmerite = 0, Emberstone = 1 }, Config)
	expect.equal(summary.total, 120, "total")
	expect.equal(#summary.lines, 2, "line count")
	local first, second = summary.lines[1], summary.lines[2]
	expect.equal(first.oreId, "Frostcopper")
	expect.equal(first.count, 12)
	expect.equal(first.price, 5)
	expect.equal(first.subtotal, 60)
	expect.equal(second.oreId, "Emberstone")
	expect.equal(second.count, 1)
	expect.equal(second.price, 60)
	expect.equal(second.subtotal, 60)
end

tests["sellSummary of an empty pack is zero with no lines"] = function()
	local summary = Pack.sellSummary({ Frostcopper = 0, Glimmerite = 0, Emberstone = 0 }, Config)
	expect.equal(summary.total, 0, "total")
	expect.equal(#summary.lines, 0, "lines")
end

tests["clear empties the pack but keeps every ore key"] = function()
	local pack = { Frostcopper = 4, Glimmerite = 2, Emberstone = 1 }
	Pack.clear(pack)
	expect.equal(pack.Frostcopper, 0)
	expect.equal(pack.Glimmerite, 0)
	expect.equal(pack.Emberstone, 0)
end

tests["blackoutLoss takes half of each ore, rounded down"] = function()
	local pack = { Frostcopper = 5, Glimmerite = 1, Emberstone = 4 }
	local lost = Pack.blackoutLoss(pack, 0.5)
	expect.equal(lost.Frostcopper, 2, "lost Frostcopper")
	expect.equal(lost.Glimmerite, 0, "lost Glimmerite")
	expect.equal(lost.Emberstone, 2, "lost Emberstone")
	expect.equal(pack.Frostcopper, 3, "kept Frostcopper")
	expect.equal(pack.Glimmerite, 1, "kept Glimmerite")
	expect.equal(pack.Emberstone, 2, "kept Emberstone")
end

return tests
