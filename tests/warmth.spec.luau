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

return tests
