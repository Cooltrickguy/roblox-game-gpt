--!strict
-- Upgrades: the Workbench tracks (Pick, Pack, Coat, Forge), their costs, the
-- fork chosen at level 3, and what each level does.

local Config = require("../src/shared/Config")
local Upgrades = require("../src/shared/Logic/Upgrades")
local expect = require("./expect")

local tests = {}

tests["every track starts at level 1 and buys levels 2 to 5"] = function()
	expect.equal(Upgrades.costToNext(1, Config), 50, "level 2")
	expect.equal(Upgrades.costToNext(2, Config), 150, "level 3")
	expect.equal(Upgrades.costToNext(3, Config), 400, "level 4")
	expect.equal(Upgrades.costToNext(4, Config), 1000, "level 5")
	expect.equal(Upgrades.costToNext(5, Config), nil, "already at max")
end

tests["buying needs enough coins and a level to go"] = function()
	local ok, reason = Upgrades.buyCheck(1, 50, Config)
	expect.equal(ok, true, "exactly enough")
	expect.equal(reason, nil)
	ok, reason = Upgrades.buyCheck(2, 149, Config)
	expect.equal(ok, false, "one coin short")
	expect.equal(reason, "coins")
	ok, reason = Upgrades.buyCheck(5, 99999, Config)
	expect.equal(ok, false, "max level")
	expect.equal(reason, "max")
end

tests["a fork only counts from level 3, and only a real fork for that track"] = function()
	expect.equal(Upgrades.activeFork(2, "WideSwing", Config), nil, "level 2")
	expect.equal(Upgrades.activeFork(3, "WideSwing", Config), "WideSwing", "level 3")
	expect.equal(Upgrades.activeFork(5, "", Config), nil, "none chosen")
	expect.equal(Upgrades.isFork("Pick", "IceBreaker", Config), true)
	expect.equal(Upgrades.isFork("Pick", "BigPack", Config), false, "another track's fork")
	expect.equal(Upgrades.isFork("Forge", "BigPack", Config), false, "the Forge has no fork")
	expect.equal(Upgrades.isFork("Nope", "WideSwing", Config), false, "not a track")
end

tests["pick damage follows the level; Ice Breaker hits hard ice harder"] = function()
	expect.equal(Upgrades.pickDamage(1, nil, 3, Config), 1.5, "level 1, Snowpack")
	expect.equal(Upgrades.pickDamage(3, "IceBreaker", 3, Config), 3, "Ice Breaker does nothing in Snowpack")
	expect.equal(Upgrades.pickDamage(3, "IceBreaker", 6, Config), 4.5, "Ice Breaker in Blue Ice")
	expect.equal(Upgrades.pickDamage(3, "WideSwing", 6, Config), 3, "Wide Swing keeps normal damage")
end

tests["pack capacity grows with level; Big Pack adds half"] = function()
	expect.equal(Upgrades.packCapacity(1, nil, Config), 20, "level 1")
	expect.equal(Upgrades.packCapacity(2, nil, Config), 30, "level 2")
	expect.equal(Upgrades.packCapacity(3, "BigPack", Config), 67, "level 3 with Big Pack (45 × 1.5, rounded down)")
	expect.equal(Upgrades.packCapacity(3, "OreSense", Config), 45, "Ore Sense keeps normal capacity")
	expect.equal(Config.Pack.baseCapacity, Upgrades.packCapacity(1, nil, Config), "base matches level 1")
end

tests["a better coat slows the drain; Thick Coat slows it more"] = function()
	expect.near(Upgrades.coatDrainFactor(1, nil, Config), 1, 1e-9, "level 1")
	expect.near(Upgrades.coatDrainFactor(3, nil, Config), 0.76, 1e-9, "level 3")
	expect.near(Upgrades.coatDrainFactor(3, "ThickCoat", Config), 0.57, 1e-9, "level 3, Thick Coat")
	expect.near(Upgrades.coatDrainFactor(3, "SecondWind", Config), 0.76, 1e-9, "Second Wind keeps normal drain")
end

tests["Forge levels smelt faster and hold more"] = function()
	local seconds, capacity = Upgrades.forgeStats(1, Config)
	expect.equal(seconds, 2, "level 1 seconds")
	expect.equal(capacity, 40, "level 1 capacity")
	seconds, capacity = Upgrades.forgeStats(5, Config)
	expect.equal(seconds, 0.75, "level 5 seconds")
	expect.equal(capacity, 180, "level 5 capacity")
	for level = 2, 5 do
		local s0, c0 = Upgrades.forgeStats(level - 1, Config)
		local s1, c1 = Upgrades.forgeStats(level, Config)
		expect.truthy(s1 < s0 and c1 > c0, `level {level} is better than {level - 1}`)
		expect.truthy(c1 >= 2 * Upgrades.packCapacity(level, nil, Config), `level {level} holds two packs`)
	end
end

tests["each level's effect reads as a short line"] = function()
	expect.equal(Upgrades.effectText("Pick", 2, Config), "Damage 2.25")
	expect.equal(Upgrades.effectText("Pack", 3, Config), "Holds 45 ore")
	expect.equal(Upgrades.effectText("Coat", 1, Config), "Normal cold")
	expect.equal(Upgrades.effectText("Coat", 3, Config), "Cold drains 24% slower")
	expect.equal(Upgrades.effectText("Forge", 2, Config), "1.6s per ore, holds 60")
end

return tests
