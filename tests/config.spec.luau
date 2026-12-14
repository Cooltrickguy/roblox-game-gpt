--!strict
-- Sanity checks on Config, so a typo in a tunable number is caught before upload.

local Config = require("../src/shared/Config")
local expect = require("./expect")

local tests = {}

tests["bands cover every depth exactly once"] = function()
	for z = 0, Config.Grid.depth - 1 do
		local matches = 0
		for _, band in Config.Bands do
			if band.fromZ <= z and z <= band.toZ then
				matches += 1
			end
		end
		expect.equal(matches, 1, `bands covering z={z}`)
	end
end

tests["ore names in OreOrder and OreRarityOrder exist in Ores"] = function()
	for _, name in Config.OreOrder do
		expect.truthy(Config.Ores[name], `Ores.{name}`)
	end
	for _, name in Config.OreRarityOrder do
		expect.truthy(Config.Ores[name], `Ores.{name}`)
	end
	expect.equal(#Config.OreOrder, 3, "#OreOrder")
	expect.equal(#Config.OreRarityOrder, 3, "#OreRarityOrder")
end

tests["each ore's cell matches Config.Cells"] = function()
	for name, ore in Config.Ores do
		expect.equal(ore.cell, Config.Cells[name], `Ores.{name}.cell`)
	end
end

tests["tutorial ore is inside the grid and near the face"] = function()
	local g = Config.Grid
	for i, cell in Config.TutorialOre do
		local x, y, z = cell[1], cell[2], cell[3]
		expect.truthy(x >= 0 and x < g.width, `TutorialOre[{i}] x`)
		expect.truthy(y >= 0 and y < g.height, `TutorialOre[{i}] y`)
		expect.truthy(z >= 0 and z <= 2, `TutorialOre[{i}] z`)
	end
	expect.equal(#Config.TutorialOre, 6, "#TutorialOre")
end

tests["swings come 2 to 3 times a second (owner's call after the swing preview)"] = function()
	expect.between(1 / Config.Mining.swingInterval, 2, 3, "swings per second")
end

tests["the Forge holds at least two full packs and smelts an ore in a few seconds"] = function()
	expect.truthy(Config.Forge, "Config.Forge")
	expect.equal(#Config.Forge.capacityByLevel, Config.Upgrades.maxLevel, "a capacity per level")
	expect.equal(#Config.Forge.secondsPerOreByLevel, Config.Upgrades.maxLevel, "a speed per level")
	expect.truthy(Config.Forge.capacityByLevel[1] >= 2 * Config.Pack.baseCapacity, "capacity holds two packs")
	expect.between(Config.Forge.secondsPerOreByLevel[1], 0.5, 5, "secondsPerOre")
	expect.between(Config.Forge.tickSeconds, 0.1, 1, "tickSeconds")
end

tests["every upgrade track has a cost for each level after the first"] = function()
	expect.equal(#Config.Upgrades.costs, Config.Upgrades.maxLevel - 1, "#costs")
	expect.equal(#Config.Pack.capacityByLevel, Config.Upgrades.maxLevel, "#capacityByLevel")
	expect.equal(#Config.Mining.pickDamage, Config.Upgrades.maxLevel, "#pickDamage")
	for _, track in Config.Upgrades.tracks do
		local forks = Config.Upgrades.forks[track]
		expect.truthy(forks == nil or #forks == 2, `{track} has two forks or none`)
	end
end

tests["a heater costs coins and Emberstone bars, and warms 5 blocks"] = function()
	expect.equal(Config.Heaters.costCoins, 150, "coins")
	expect.equal(Config.Heaters.costBars.Emberstone, 3, "Emberstone bars")
	expect.equal(Config.Heaters.radiusBlocks, 5, "radius")
	expect.equal(Config.Heaters.limit, 8, "limit")
end

tests["there are five pick levels"] = function()
	expect.equal(#Config.Mining.pickDamage, 5, "#pickDamage")
end

tests["every ore threshold is a number"] = function()
	for _, band in Config.Bands do
		for oreName, threshold in band.oreThreshold do
			expect.truthy(Config.Ores[oreName], `{band.name} threshold names a real ore ({oreName})`)
			expect.equal(type(threshold), "number", `{band.name}.oreThreshold.{oreName}`)
		end
	end
end

tests["the goal order names every upgrade track once"] = function()
	local seen = {}
	for _, track in Config.Upgrades.goalOrder do
		expect.truthy(table.find(Config.Upgrades.tracks, track) ~= nil, `{track} is a track`)
		expect.truthy(not seen[track], `{track} once`)
		seen[track] = true
	end
	expect.equal(#Config.Upgrades.goalOrder, #Config.Upgrades.tracks, "all tracks")
end

tests["each Pick level deals more damage than the last"] = function()
	local damage = Config.Mining.pickDamage
	for level = 2, #damage do
		expect.truthy(damage[level] > damage[level - 1], `level {level}`)
	end
	expect.equal(damage[2], 2.5, "level 2 (owner's call: nudged from 2.25)")
	expect.equal(damage[4], 5, "level 4 (owner's call: nudged from 4.5)")
end

return tests
