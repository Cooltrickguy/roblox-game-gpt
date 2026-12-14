--!strict
-- Warmth: how fast it drains in the cold, refills by a fire, and when to warn.

local Config = require("../src/shared/Config")
local Warmth = require("../src/shared/Logic/Warmth")
local expect = require("./expect")

local tests = {}

tests["drain grows with depth band"] = function()
	expect.equal(Warmth.drainPerSecond(1.0, 1, Config), 2, "Snowpack")
	expect.near(Warmth.drainPerSecond(1.6, 1, Config), 3.2, 1e-9, "Blue Ice")
	expect.equal(Warmth.drainPerSecond(2.5, 1, Config), 5, "Deep Ice")
end

tests["a better coat slows the drain"] = function()
	expect.near(Warmth.drainPerSecond(1.0, 3, Config), 1.52, 1e-9, "coat level 3")
end

tests["warmth drains in the cold and stops at zero"] = function()
	expect.equal(Warmth.step(100, 1, false, 2, Config), 98, "one second of cold")
	expect.equal(Warmth.step(1, 1, false, 2, Config), 0, "never below zero")
end

tests["warmth refills by a fire and stops at the max"] = function()
	expect.equal(Warmth.step(50, 1, true, 2, Config), 70, "one second of warmth")
	expect.equal(Warmth.step(95, 1, true, 2, Config), 100, "never above max")
end

tests["the warning starts at a quarter of max"] = function()
	expect.equal(Warmth.isWarning(25, Config), true, "at 25")
	expect.equal(Warmth.isWarning(25.1, Config), false, "at 25.1")
	expect.equal(Warmth.isWarning(0, Config), true, "at 0")
end

tests["drainWith scales the band drain by the coat factor"] = function()
	expect.near(Warmth.drainWith(1.6, 0.5, Config), 1.6, 1e-9, "Blue Ice, half drain")
	expect.near(Warmth.drainWith(1.0, 1, Config), Warmth.drainPerSecond(1.0, 1, Config), 1e-9, "matches level 1")
end

tests["Second Wind refills 30 once, when warmth would hit zero"] = function()
	local warmth, used = Warmth.secondWind(0, true, Config)
	expect.equal(warmth, 30, "refilled")
	expect.equal(used, true)
	warmth, used = Warmth.secondWind(0, false, Config)
	expect.equal(warmth, 0, "already used this trip")
	expect.equal(used, false)
	warmth, used = Warmth.secondWind(12, true, Config)
	expect.equal(warmth, 12, "not at zero yet")
	expect.equal(used, false)
end

tests["seconds left in the cold, at the current drain"] = function()
	expect.equal(Warmth.secondsLeft(60, 2), 30, "60 warmth at 2 a second")
	expect.equal(Warmth.secondsLeft(10, 4), 2.5)
	expect.equal(Warmth.secondsLeft(50, 0), nil, "not draining")
end

tests["the screen mood: warm, or colder the deeper you are"] = function()
	expect.equal(Warmth.mood("Camp", 3), "warm", "warm zones win")
	expect.equal(Warmth.mood("Heater", 2), "warm")
	expect.equal(Warmth.mood(nil, 1), "cold1", "Snowpack")
	expect.equal(Warmth.mood(nil, 3), "cold3", "Deep Ice")
	expect.equal(Warmth.mood(nil, nil), "cold1", "cold but not in a claim")
end

tests["where warm zones overlap, the most specific one names where you are"] = function()
	expect.equal(Warmth.pickZone({ "Town", "Camp" }), "Camp", "a camp inside the town's warmth")
	expect.equal(Warmth.pickZone({ "Camp", "Town" }), "Camp", "either order")
	expect.equal(Warmth.pickZone({ "Heater", "Town" }), "Town")
	expect.equal(Warmth.pickZone({ "Heater" }), "Heater")
	expect.equal(Warmth.pickZone({}), nil)
end

return tests
