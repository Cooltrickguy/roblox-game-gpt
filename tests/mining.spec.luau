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
	expect.equal(Mining.hitsToBreak(Cells.Snowpack, 0, 1, false, Config), 2, "Snowpack, pick 1")
	expect.equal(Mining.hitsToBreak(Cells.BlueIce, 30, 1, false, Config), 4, "Blue Ice, pick 1")
	expect.equal(Mining.hitsToBreak(Cells.DeepIce, 60, 5, false, Config), 2, "Deep Ice, pick 5")
end

-- Swings were slowed from 4 a second to under 3, with more damage per hit.
-- Breaking a block should still take about as long as it did before: within
-- one swing of the old time, for every band's plain ice and every pick.
tests["slower swings break plain ice about as fast as the old 4-a-second swings"] = function()
	local OLD_INTERVAL = 0.25
	local OLD_DAMAGE = { 1, 1.5, 2, 3, 4 }
	for _, band in Config.Bands do
		for level, oldDamage in OLD_DAMAGE do
			local oldSeconds = math.ceil(band.hardness / oldDamage) * OLD_INTERVAL
			local hits = Mining.hitsToBreak(band.cell, band.fromZ, level, false, Config)
			local seconds = (hits :: number) * Config.Mining.swingInterval
			expect.near(seconds, oldSeconds, Config.Mining.swingInterval, `{band.name}, pick {level}`)
		end
	end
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

-- What the client does with the block under the cursor.
tests["aim state: ok, too far, not yours, or ore with a full pack"] = function()
	local reach = 18
	local function aim(distance, slot, isOre, packFull)
		return Mining.aimState({
			distance = distance,
			reach = reach,
			targetSlot = slot,
			mySlot = 2,
			isOre = isOre,
			packFull = packFull,
		})
	end
	expect.equal(aim(10, 2, false, false), "ok", "close, own claim")
	expect.equal(aim(10, 2, true, false), "ok", "ore with room in the pack")
	expect.equal(aim(10, 2, false, true), "ok", "plain ice with a full pack")
	expect.equal(aim(10, 2, true, true), "fullOre", "ore with a full pack")
	expect.equal(aim(25, 2, false, false), "tooFar", "out of reach")
	expect.equal(aim(10, 3, false, false), "notYours", "someone else's claim")
	expect.equal(aim(25, 3, true, true), "notYours", "someone else's claim wins over distance")
	expect.equal(
		Mining.aimState({ distance = 5, reach = reach, targetSlot = 1, mySlot = nil, isOre = false, packFull = false }),
		"notYours",
		"no claim yet"
	)
end

tests["aim state: the Supply Cabin can't be mined"] = function()
	local function aim(distance, slot)
		return Mining.aimState({
			distance = distance,
			reach = 18,
			targetSlot = slot,
			mySlot = 2,
			isOre = false,
			packFull = false,
			unbreakable = true,
		})
	end
	expect.equal(aim(10, 2), "cabin", "close, own claim")
	expect.equal(aim(25, 2), "cabin", "the cabin hint wins over distance")
	expect.equal(aim(10, 3), "notYours", "someone else's claim still says so")
	expect.equal(Mining.hitsFor(Cells.Cabin, 21, 3, false, Config), nil, "no number of hits breaks it")
end

tests["hitsFor takes a damage value (for upgrades and forks)"] = function()
	expect.equal(Mining.hitsFor(Cells.BlueIce, 30, 1.5, false, Config), 4, "level 1 damage")
	expect.equal(Mining.hitsFor(Cells.BlueIce, 30, 4.5, false, Config), 2, "Ice Breaker at level 3")
	expect.equal(Mining.hitsFor(Cells.BlueIce, 30, 4.5, true, Config), 1, "thawed too")
	expect.equal(Mining.hitsFor(Cells.Air, 30, 3, false, Config), nil, "air")
	expect.equal(Mining.bandHardness(0, Config), 3, "Snowpack hardness")
	expect.equal(Mining.bandHardness(60, Config), 10, "Deep Ice hardness")
end

return tests
