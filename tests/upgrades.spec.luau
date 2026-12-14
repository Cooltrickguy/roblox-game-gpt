--!strict
-- Upgrades: the Workbench tracks (Pick, Pack, Coat, Forge), their costs, the
-- fork chosen at level 3, and what each level does.

local Config = require("../src/shared/Config")
local Upgrades = require("../src/shared/Logic/Upgrades")
local Mining = require("../src/shared/Logic/Mining")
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
	expect.equal(Upgrades.effectText("Pick", 2, Config), "Damage 2.5")
	expect.equal(Upgrades.effectText("Pack", 3, Config), "Holds 45 ore")
	expect.equal(Upgrades.effectText("Coat", 1, Config), "Normal cold")
	expect.equal(Upgrades.effectText("Coat", 3, Config), "Cold drains 24% slower")
	expect.equal(Upgrades.effectText("Forge", 2, Config), "1.6s per ore, holds 60")
end

-- Progression pass: every purchase should visibly help, and say how.

tests["swings per band match the mining rules"] = function()
	local ore = Config.Cells.Glimmerite
	for level = 1, Config.Upgrades.maxLevel do
		for _, fork in { "", "IceBreaker" } do
			local bands = Upgrades.swingsByBand(level, fork, Config)
			expect.equal(#bands, #Config.Bands, "one entry per band")
			for i, band in Config.Bands do
				local damage = Upgrades.pickDamage(level, fork, band.hardness, Config)
				expect.equal(bands[i].name, band.name, "band name")
				expect.equal(bands[i].ice, Mining.hitsFor(band.cell, band.fromZ, damage, false, Config), `ice L{level} {band.name}`)
				expect.equal(bands[i].ore, Mining.hitsFor(ore, band.fromZ, damage, false, Config), `ore L{level} {band.name}`)
			end
		end
	end
	local first = Upgrades.swingsByBand(1, nil, Config)
	expect.equal(first[1].ice, 2, "Snowpack ice at level 1")
	expect.equal(first[1].ore, 4, "Snowpack ore at level 1")
end

tests["every Pick level cuts swings in Snowpack or Blue Ice"] = function()
	for level = 1, Config.Upgrades.maxLevel - 1 do
		local now = Upgrades.swingsByBand(level, nil, Config)
		local next = Upgrades.swingsByBand(level + 1, nil, Config)
		local helps = false
		for i = 1, 2 do
			if next[i].ice < now[i].ice or next[i].ore < now[i].ore then
				helps = true
			end
		end
		expect.truthy(helps, `Pick level {level + 1} helps where newer players mine`)
	end
end

tests["the next Pick level says which swings it saves"] = function()
	expect.equal(
		Upgrades.benefitText("Pick", 1, Config, { deepestBand = 1 }),
		"Swings: Snowpack ore 4 → 2 · Blue Ice 4 → 3, ore 6 → 4"
	)
	expect.equal(
		Upgrades.benefitText("Pick", 2, Config, { deepestBand = 1 }),
		"Swings: Snowpack 2 → 1 · Blue Ice 3 → 2, ore 4 → 3"
	)
	-- From the deepest band it shows that band and the one before it.
	expect.equal(
		Upgrades.benefitText("Pick", 3, Config, { deepestBand = 3 }),
		"Swings: Blue Ice ore 3 → 2 · Deep Ice 4 → 2, ore 4 → 3"
	)
	-- Nothing changes in Snowpack at level 5, so only Blue Ice shows.
	expect.equal(Upgrades.benefitText("Pick", 4, Config, { deepestBand = 1 }), "Swings: Blue Ice 2 → 1")
	-- Ice Breaker counts.
	expect.equal(
		Upgrades.benefitText("Pick", 3, Config, { deepestBand = 2, fork = "IceBreaker" }),
		"Swings: Blue Ice 2 → 1 · Deep Ice 3 → 2, ore 3 → 2"
	)
	-- Without context it assumes a new player in Snowpack.
	expect.equal(Upgrades.benefitText("Pick", 1, Config), Upgrades.benefitText("Pick", 1, Config, { deepestBand = 1 }))
end

tests["the other tracks say what the next level means in play"] = function()
	expect.equal(
		Upgrades.benefitText("Coat", 1, Config, { deepestBand = 1 }),
		"Full bar lasts: Snowpack 50s → 57s · Blue Ice 32s → 36s"
	)
	expect.equal(Upgrades.benefitText("Pack", 1, Config), "Carry 10 more ore each trip")
	expect.equal(Upgrades.benefitText("Pack", 3, Config, { fork = "BigPack" }), "Carry 30 more ore each trip")
	expect.equal(Upgrades.benefitText("Forge", 1, Config, { packCapacity = 20 }), "A full pack smelts in 40s → 32s")
	expect.equal(Upgrades.benefitText("Pick", 5, Config), "", "nothing past max")
end

tests["the goal is your pinned track, or else the cheapest next level"] = function()
	local fresh = { Pick = 1, Pack = 1, Coat = 1, Forge = 1 }
	local track, cost = Upgrades.nextGoal(fresh, nil, Config)
	expect.equal(track, "Pick", "ties go in goal order")
	expect.equal(cost, 50, "cost")
	expect.equal(Upgrades.nextGoal({ Pick = 2, Pack = 1, Coat = 1, Forge = 1 }, nil, Config), "Coat", "Coat next")
	expect.equal(Upgrades.nextGoal({ Pick = 2, Pack = 1, Coat = 2, Forge = 1 }, "", Config), "Pack", "then Pack")
	local t2, c2 = Upgrades.nextGoal({ Pick = 2, Pack = 2, Coat = 2, Forge = 2 }, nil, Config)
	expect.equal(t2, "Pick", "round two")
	expect.equal(c2, 150, "round two cost")
	expect.equal(Upgrades.nextGoal(fresh, "Forge", Config), "Forge", "pinned")
	expect.equal(Upgrades.nextGoal({ Pick = 1, Pack = 1, Coat = 1, Forge = 5 }, "Forge", Config), "Pick", "pinned but maxed")
	expect.equal(Upgrades.nextGoal(fresh, "Bogus", Config), "Pick", "unknown pin ignored")
	expect.equal(Upgrades.nextGoal({}, nil, Config), "Pick", "missing levels count as 1")
	local done, none = Upgrades.nextGoal({ Pick = 5, Pack = 5, Coat = 5, Forge = 5 }, nil, Config)
	expect.equal(done, nil, "all maxed")
	expect.equal(none, nil, "no cost")
end

tests["only real tracks can be a goal"] = function()
	expect.truthy(Upgrades.isTrack("Coat", Config), "Coat")
	expect.truthy(not Upgrades.isTrack("Bogus", Config), "Bogus")
	expect.truthy(not Upgrades.isTrack("", Config), "empty")
end

tests["counts the upgrades you can afford right now"] = function()
	local fresh = { Pick = 1, Pack = 1, Coat = 1, Forge = 1 }
	expect.equal(Upgrades.affordableCount(fresh, 49, Config), 0, "49 coins")
	expect.equal(Upgrades.affordableCount(fresh, 50, Config), 4, "50 coins: every level 2")
	expect.equal(Upgrades.affordableCount({ Pick = 2, Pack = 1, Coat = 5, Forge = 1 }, 100, Config), 2, "Pack and Forge")
	expect.equal(Upgrades.affordableCount({}, 50, Config), 4, "missing levels count as 1")
end

tests["levels 4 and 5 wait for the Supply Cabin"] = function()
	local ok, reason = Upgrades.buyCheck(3, 999, Config, false)
	expect.truthy(not ok, "level 4 locked")
	expect.equal(reason, "cabin", "reason")
	expect.truthy((Upgrades.buyCheck(3, 999, Config, true)), "open after the cabin")
	expect.truthy((Upgrades.buyCheck(2, 999, Config, false)), "level 3 never needs it")
	local _, maxed = Upgrades.buyCheck(5, 999, Config, false)
	expect.equal(maxed, "max", "max wins")
	local _, poor = Upgrades.buyCheck(3, 10, Config, false)
	expect.equal(poor, "cabin", "the cabin is the first thing to fix")
	expect.truthy(Upgrades.isLocked(3, false, Config), "isLocked")
	expect.truthy(not Upgrades.isLocked(3, true, Config), "unlocked")
	expect.truthy(not Upgrades.isLocked(5, false, Config), "nothing above max to lock")
end

tests["the goal skips locked levels, and says when only the cabin is left"] = function()
	local levels = { Pick = 3, Pack = 2, Coat = 3, Forge = 3 }
	local track, cost, needsCabin = Upgrades.nextGoal(levels, nil, Config, false)
	expect.equal(track, "Pack", "the only open level")
	expect.equal(cost, 150, "cost")
	expect.truthy(not needsCabin, "something open")
	expect.equal(Upgrades.nextGoal(levels, "Pick", Config, false), "Pack", "a locked pin falls back")
	expect.equal(Upgrades.nextGoal(levels, "Pick", Config, true), "Pick", "the pin once open")
	local none, noCost, cabin = Upgrades.nextGoal({ Pick = 3, Pack = 3, Coat = 3, Forge = 3 }, nil, Config, false)
	expect.equal(none, nil, "nothing to buy")
	expect.equal(noCost, nil, "no cost")
	expect.truthy(cabin, "needs the cabin")
	local _, _, done = Upgrades.nextGoal({ Pick = 5, Pack = 5, Coat = 5, Forge = 5 }, nil, Config, false)
	expect.truthy(not done, "all maxed is not a cabin goal")
end

tests["locked levels don't count as affordable"] = function()
	expect.equal(Upgrades.affordableCount({ Pick = 3, Pack = 3, Coat = 2, Forge = 1 }, 999, Config, false), 2, "Coat and Forge")
	expect.equal(Upgrades.affordableCount({ Pick = 3, Pack = 3, Coat = 2, Forge = 1 }, 999, Config, true), 4, "all four")
end

return tests
