--!strict
-- The ore a player is carrying: adding, selling, clearing, and blackout loss.
--
-- A pack is a table of ore name → count, e.g.
--     { Frostcopper = 3, Glimmerite = 1, Emberstone = 0 }
-- Functions change the pack in place; the server owns the only real copy.
--
-- Pure logic: no requires and no Roblox globals, so Lune can test it.

export type PackData = { [string]: number }

export type SellLine = { oreId: string, count: number, price: number, subtotal: number }
export type SellSummary = { total: number, lines: { SellLine } }

local Pack = {}

function Pack.count(pack: PackData): number
	local total = 0
	for _, count in pack do
		total += count
	end
	return total
end

-- Adds up to `count` ore without going over capacity. Returns how many fit.
function Pack.add(pack: PackData, oreId: string, count: number, capacity: number): number
	local space = math.max(0, capacity - Pack.count(pack))
	local added = math.clamp(count, 0, space)
	pack[oreId] = (pack[oreId] or 0) + added
	return added
end

-- What selling the whole pack is worth, one line per ore (in display order).
function Pack.sellSummary(pack: PackData, config: any): SellSummary
	local lines: { SellLine } = {}
	local total = 0
	for _, oreId in config.OreOrder do
		local count = pack[oreId] or 0
		if count > 0 then
			local price = config.Ores[oreId].price
			local subtotal = count * price
			table.insert(lines, { oreId = oreId, count = count, price = price, subtotal = subtotal })
			total += subtotal
		end
	end
	return { total = total, lines = lines }
end

function Pack.clear(pack: PackData)
	for oreId in pack do
		pack[oreId] = 0
	end
end

-- Removes floor(count × loseFraction) of each ore. Returns what was lost.
function Pack.blackoutLoss(pack: PackData, loseFraction: number): PackData
	local lost: PackData = {}
	for oreId, count in pack do
		local loss = math.floor(count * loseFraction)
		lost[oreId] = loss
		pack[oreId] = count - loss
	end
	return lost
end

return Pack
