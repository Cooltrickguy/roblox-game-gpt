--!strict
-- MinedCodec turns the set of mined cells into a compact save string and back.

local MinedCodec = require("../src/shared/Logic/MinedCodec")
local expect = require("./expect")

local CELLS = 38400 -- 24 × 20 × 80

local function sortedKeys(set: { [number]: true }): { number }
	local keys = {}
	for k in set do
		table.insert(keys, k)
	end
	table.sort(keys)
	return keys
end

local tests = {}

tests["an empty set encodes to an empty string"] = function()
	expect.equal(MinedCodec.encode({}, CELLS), "")
end

tests["an empty string decodes to an empty set"] = function()
	expect.equal(next(MinedCodec.decode("", CELLS)), nil)
end

tests["a round trip returns exactly the same cells"] = function()
	local mined = { [1] = true, [2] = true, [481] = true, [38400] = true }
	local keys = sortedKeys(MinedCodec.decode(MinedCodec.encode(mined, CELLS), CELLS))
	expect.equal(#keys, 4, "cell count")
	expect.equal(keys[1], 1)
	expect.equal(keys[2], 2)
	expect.equal(keys[3], 481)
	expect.equal(keys[4], 38400)
end

tests["the encoded text is plain base64"] = function()
	local text = MinedCodec.encode({ [7] = true, [9000] = true }, CELLS)
	expect.truthy(string.match(text, "^[A-Za-z0-9+/=]+$"), "base64 characters only")
end

tests["the encoding matches standard base64 of the packed bits"] = function()
	-- Cells 1, 10 and 24 set bytes 0x01, 0x02 and 0x80; Python's base64 gives "AQKA".
	expect.equal(MinedCodec.encode({ [1] = true, [10] = true, [24] = true }, 24), "AQKA")
	-- Two bytes need one "=" of padding.
	expect.equal(MinedCodec.encode({ [1] = true }, 16), "AQA=")
end

tests["a non-empty set encodes to a fixed 6400 characters"] = function()
	expect.equal(#MinedCodec.encode({ [5] = true }, CELLS), 6400)
end

tests["a round trip works when the cell count is not a multiple of 8"] = function()
	local mined = { [1] = true, [10] = true, [13] = true }
	local keys = sortedKeys(MinedCodec.decode(MinedCodec.encode(mined, 13), 13))
	expect.equal(#keys, 3, "cell count")
	expect.equal(keys[3], 13)
end

tests["damaged save text decodes to an empty set instead of erroring"] = function()
	expect.equal(next(MinedCodec.decode("not base64!", CELLS)), nil, "bad characters")
	expect.equal(next(MinedCodec.decode("QUJD=", CELLS)), nil, "bad length")
end

tests["cells beyond the cell count are ignored when decoding"] = function()
	-- Encoded for a bigger grid, decoded for a smaller one.
	local text = MinedCodec.encode({ [3] = true, [20] = true }, 24)
	local keys = sortedKeys(MinedCodec.decode(text, 16))
	expect.equal(#keys, 1, "cell count")
	expect.equal(keys[1], 3)
end

return tests
