--!strict
-- Heaters: where one can go, what it costs, and which blocks it thaws.

local Config = require("../src/shared/Config")
local Grid = require("../src/shared/Logic/Grid")
local Heaters = require("../src/shared/Logic/Heaters")
local expect = require("./expect")

local DIMS = Config.Grid

local tests = {}

local function spot(overrides: { [string]: any }?)
	local p: { [string]: any } = {
		inOwnClaim = true,
		supported = true,
		occupied = false,
		placed = 0,
		stock = 0,
		freeAvailable = false,
		coins = 1000,
		bars = { Emberstone = 5 },
	}
	for key, value in overrides or {} do
		p[key] = value
	end
	return p
end

tests["a heater goes in your own tunnel, on something solid, in a free cell"] = function()
	expect.equal(select(2, Heaters.placeCheck(spot({ inOwnClaim = false }), Config)), "notInClaim")
	expect.equal(select(2, Heaters.placeCheck(spot({ supported = false }), Config)), "noSupport")
	expect.equal(select(2, Heaters.placeCheck(spot({ occupied = true }), Config)), "occupied")
	local ok, reason = Heaters.placeCheck(spot(), Config)
	expect.equal(ok, true)
	expect.equal(reason, nil)
end

tests["the claim holds at most 8 heaters, placed or carried"] = function()
	expect.equal(select(2, Heaters.placeCheck(spot({ placed = 8 }), Config)), "limit")
	local ok, _, payment = Heaters.placeCheck(spot({ placed = 7, stock = 1 }), Config)
	expect.equal(ok, true, "placing a carried heater never breaks the limit")
	expect.equal(payment, "stock")
end

tests["a carried heater is used first, then the free one, then you buy"] = function()
	expect.equal(select(3, Heaters.placeCheck(spot({ stock = 1, freeAvailable = true }), Config)), "stock")
	expect.equal(select(3, Heaters.placeCheck(spot({ freeAvailable = true, coins = 0, bars = {} }), Config)), "free")
	expect.equal(select(3, Heaters.placeCheck(spot(), Config)), "buy")
end

tests["buying costs 150 coins and 3 Emberstone bars"] = function()
	expect.equal(select(2, Heaters.placeCheck(spot({ coins = 149 }), Config)), "cost", "a coin short")
	expect.equal(select(2, Heaters.placeCheck(spot({ bars = { Emberstone = 2 } }), Config)), "cost", "a bar short")
	expect.equal(select(1, Heaters.placeCheck(spot({ coins = 150, bars = { Emberstone = 3 } }), Config)), true)
end

tests["blocks within 5 blocks of a heater are thawed"] = function()
	local heater = Grid.index(DIMS, 10, 0, 10)
	expect.equal(Heaters.isThawed(DIMS, Grid.index(DIMS, 15, 0, 10), { heater }, Config), true, "5 across")
	expect.equal(Heaters.isThawed(DIMS, Grid.index(DIMS, 16, 0, 10), { heater }, Config), false, "6 across")
	expect.equal(Heaters.isThawed(DIMS, Grid.index(DIMS, 13, 4, 10), { heater }, Config), true, "3-4-5 diagonal")
	expect.equal(Heaters.isThawed(DIMS, Grid.index(DIMS, 14, 4, 10), { heater }, Config), false, "just past the diagonal")
	expect.equal(Heaters.isThawed(DIMS, heater, {}, Config), false, "no heaters")
end

tests["cellsNear lists every in-bounds cell in the radius"] = function()
	local cells = Heaters.cellsNear(DIMS, Grid.index(DIMS, 0, 0, 0), Config)
	local heater = Grid.index(DIMS, 0, 0, 0)
	for _, index in cells do
		expect.equal(Heaters.isThawed(DIMS, index, { heater }, Config), true, `cell {index}`)
	end
	-- A corner sees one eighth of the ball: x, y, z all >= 0 within radius 5.
	local count = 0
	for x = 0, 5 do
		for y = 0, 5 do
			for z = 0, 5 do
				if x * x + y * y + z * z <= 25 then
					count += 1
				end
			end
		end
	end
	expect.equal(#cells, count)
end

tests["the outer face glows in front of a heater, however deep it is"] = function()
	local heater = Grid.index(DIMS, 10, 2, 40)
	expect.equal(Heaters.faceGlow(DIMS, Grid.index(DIMS, 10, 2, 0), { heater }, Config), true, "straight in front")
	expect.equal(Heaters.faceGlow(DIMS, Grid.index(DIMS, 13, 6, 0), { heater }, Config), true, "3-4-5 off to the side")
	expect.equal(Heaters.faceGlow(DIMS, Grid.index(DIMS, 16, 2, 0), { heater }, Config), false, "too far to the side")
	expect.equal(Heaters.faceGlow(DIMS, Grid.index(DIMS, 10, 2, 1), { heater }, Config), false, "not on the face")
end

tests["faceCellsNear lists the face cells a heater lights"] = function()
	local heater = Grid.index(DIMS, 0, 0, 30)
	local cells = Heaters.faceCellsNear(DIMS, heater, Config)
	for _, index in cells do
		local _, _, z = Grid.coords(DIMS, index)
		expect.equal(z, 0, "on the face")
		expect.equal(Heaters.faceGlow(DIMS, index, { heater }, Config), true, `cell {index}`)
	end
	local count = 0
	for x = 0, 5 do
		for y = 0, 5 do
			if x * x + y * y <= 25 then
				count += 1
			end
		end
	end
	expect.equal(#cells, count, "a quarter disc at the corner")
end

return tests
