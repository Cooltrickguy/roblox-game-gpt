--!strict
-- Turns the set of mined cells in a claim into a short save string, and back.
--
-- Each cell is one bit (1 = mined), packed eight to a byte and written as
-- base64. A claim of 38,400 cells always encodes to 6,400 characters, however
-- much of it is dug out. An empty set encodes to "" so a new player's save stays tiny.
--
-- Pure logic: no requires and no Roblox globals, so Lune can test it.

local MinedCodec = {}

export type MinedSet = { [number]: true }

local ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local PAD = string.byte("=")

local toChar: { [number]: string } = {} -- 0..63 → character
local toValue: { [number]: number } = {} -- character code → 0..63
for i = 1, #ALPHABET do
	local char = string.sub(ALPHABET, i, i)
	toChar[i - 1] = char
	toValue[string.byte(char)] = i - 1
end

function MinedCodec.encode(mined: MinedSet, cellCount: number): string
	local byteCount = math.ceil(cellCount / 8)
	local bytes = table.create(byteCount, 0)
	local any = false

	for index in mined do
		if index >= 1 and index <= cellCount and index % 1 == 0 then
			local byteIndex = (index - 1) // 8 + 1
			bytes[byteIndex] = bit32.bor(bytes[byteIndex], bit32.lshift(1, (index - 1) % 8))
			any = true
		end
	end
	if not any then
		return ""
	end

	local out = table.create(math.ceil(byteCount / 3) * 4)
	for i = 1, byteCount, 3 do
		local b1, b2, b3 = bytes[i], bytes[i + 1], bytes[i + 2]
		local n = b1 * 65536 + (b2 or 0) * 256 + (b3 or 0)
		table.insert(out, toChar[n // 262144])
		table.insert(out, toChar[(n // 4096) % 64])
		table.insert(out, if b2 then toChar[(n // 64) % 64] else "=")
		table.insert(out, if b3 then toChar[n % 64] else "=")
	end
	return table.concat(out)
end

-- Reads base64 into a list of byte values. Returns nil if the text is damaged.
local function readBytes(text: string): { number }?
	local length = #text
	if length % 4 ~= 0 then
		return nil
	end

	local bytes = table.create(length // 4 * 3)
	for i = 1, length, 4 do
		local c1, c2, c3, c4 = string.byte(text, i, i + 3)
		local isLast = i + 3 == length
		local pad3, pad4 = c3 == PAD, c4 == PAD
		if (pad3 or pad4) and not isLast then
			return nil
		end
		if pad3 and not pad4 then
			return nil
		end

		local v1, v2 = toValue[c1], toValue[c2]
		local v3 = if pad3 then 0 else toValue[c3]
		local v4 = if pad4 then 0 else toValue[c4]
		if v1 == nil or v2 == nil or v3 == nil or v4 == nil then
			return nil
		end

		local n = v1 * 262144 + v2 * 4096 + v3 * 64 + v4
		table.insert(bytes, n // 65536)
		if not pad3 then
			table.insert(bytes, (n // 256) % 256)
		end
		if not pad4 then
			table.insert(bytes, n % 256)
		end
	end
	return bytes
end

-- Damaged text decodes to an empty set (the claim starts fresh) rather than
-- erroring, so one bad save can never stop a player from joining.
function MinedCodec.decode(text: string, cellCount: number): MinedSet
	local mined: MinedSet = {}
	if text == "" then
		return mined
	end

	local bytes = readBytes(text)
	if bytes == nil then
		return mined
	end

	for byteIndex, value in bytes do
		if value ~= 0 then
			for bit = 0, 7 do
				if bit32.btest(value, bit32.lshift(1, bit)) then
					local index = (byteIndex - 1) * 8 + bit + 1
					if index <= cellCount then
						mined[index] = true
					end
				end
			end
		end
	end
	return mined
end

return MinedCodec
