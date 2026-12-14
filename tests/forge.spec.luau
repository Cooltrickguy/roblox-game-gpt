--!strict
-- Forge: loading ore from the pack, smelting it into bars over time, and
-- collecting the finished bars.

local Config = require("../src/shared/Config")
local Forge = require("../src/shared/Logic/Forge")
local expect = require("./expect")

local ORDER = Config.OreRarityOrder -- Emberstone, Glimmerite, Frostcopper

local function ores(frostcopper: number, glimmerite: number, emberstone: number)
	return { Frostcopper = frostcopper, Glimmerite = glimmerite, Emberstone = emberstone }
end

local function emptyForge()
	return { queue = ores(0, 0, 0), ready = ores(0, 0, 0), progress = 0 }
end

local tests = {}

tests["load moves every ore from the pack when there is room"] = function()
	local forge = emptyForge()
	local pack = ores(3, 1, 2)
	local loaded, total = Forge.load(forge, pack, 40, ORDER)
	expect.equal(total, 6, "total loaded")
	expect.equal(loaded.Frostcopper, 3, "Frostcopper loaded")
	expect.equal(loaded.Emberstone, 2, "Emberstone loaded")
	expect.equal(Forge.queued(forge), 6, "queued")
	expect.equal(pack.Frostcopper + pack.Glimmerite + pack.Emberstone, 0, "pack after")
end

tests["load stops at capacity, rarest ore first, and leaves the rest in the pack"] = function()
	local forge = emptyForge()
	forge.queue.Frostcopper = 36
	local pack = ores(5, 2, 1)
	local loaded, total = Forge.load(forge, pack, 40, ORDER)
	expect.equal(total, 4, "total loaded")
	expect.equal(loaded.Emberstone, 1, "Emberstone loaded")
	expect.equal(loaded.Glimmerite, 2, "Glimmerite loaded")
	expect.equal(loaded.Frostcopper, 1, "Frostcopper loaded")
	expect.equal(pack.Frostcopper, 4, "Frostcopper left in pack")
	expect.equal(Forge.queued(forge), 40, "queued")
end

tests["load into a full Forge moves nothing"] = function()
	local forge = emptyForge()
	forge.queue.Glimmerite = 40
	local pack = ores(2, 0, 0)
	local _, total = Forge.load(forge, pack, 40, ORDER)
	expect.equal(total, 0, "total loaded")
	expect.equal(pack.Frostcopper, 2, "pack untouched")
end

tests["step smelts one ore per secondsPerOre, rarest first"] = function()
	local forge = emptyForge()
	forge.queue.Frostcopper = 2
	forge.queue.Emberstone = 1
	expect.equal(Forge.step(forge, 2, 2, ORDER), 1, "bars after 2 s")
	expect.equal(forge.ready.Emberstone, 1, "Emberstone smelts first")
	expect.equal(forge.queue.Emberstone, 0, "Emberstone left in queue")
	expect.equal(Forge.step(forge, 1, 2, ORDER), 0, "bars after 1 more second")
	expect.equal(forge.progress, 1, "progress carries over")
	expect.equal(Forge.step(forge, 3, 2, ORDER), 2, "bars after 3 more seconds")
	expect.equal(forge.ready.Frostcopper, 2, "Frostcopper bars")
	expect.equal(Forge.queued(forge), 0, "queue empty")
	expect.equal(forge.progress, 0, "no progress kept once the queue is empty")
end

tests["a long step never smelts more ore than is queued"] = function()
	local forge = emptyForge()
	forge.queue.Frostcopper = 3
	expect.equal(Forge.step(forge, 100, 2, ORDER), 3, "bars")
	expect.equal(Forge.readyCount(forge), 3, "ready")
	expect.equal(forge.progress, 0, "progress")
end

tests["step with an empty queue does nothing"] = function()
	local forge = emptyForge()
	expect.equal(Forge.step(forge, 5, 2, ORDER), 0, "bars")
	expect.equal(forge.progress, 0, "progress")
end

tests["step ignores time that runs backwards"] = function()
	local forge = emptyForge()
	forge.queue.Frostcopper = 1
	forge.progress = 1
	expect.equal(Forge.step(forge, -5, 2, ORDER), 0, "bars")
	expect.equal(forge.progress, 1, "progress unchanged")
end

tests["collect moves finished bars into the carried bars"] = function()
	local forge = emptyForge()
	forge.ready = ores(2, 1, 0)
	local bars = ores(1, 0, 0)
	local collected, total = Forge.collect(forge, bars)
	expect.equal(total, 3, "total collected")
	expect.equal(collected.Glimmerite, 1, "Glimmerite collected")
	expect.equal(bars.Frostcopper, 3, "Frostcopper bars carried")
	expect.equal(bars.Glimmerite, 1, "Glimmerite bars carried")
	expect.equal(Forge.readyCount(forge), 0, "nothing left in the Forge")
end

tests["secondsLeft is the whole queue minus progress so far"] = function()
	local forge = emptyForge()
	forge.queue.Frostcopper = 3
	forge.progress = 0.5
	expect.equal(Forge.secondsLeft(forge, 2), 5.5, "seconds left")
	expect.equal(Forge.secondsLeft(emptyForge(), 2), 0, "empty forge")
end

return tests
