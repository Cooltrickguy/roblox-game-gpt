--!strict
-- What each cell of a claim is made of, worked out from the claim's seed.
--
-- Nothing about the glacier is stored: the same seed always gives the same
-- ice and ore, so a save only needs the seed and which cells were mined.
-- Ore veins come from smooth 3D noise, so ore forms clumps and seams rather
-- than random speckles. Rarer ores are checked first so they win any overlap.
--
-- Pure logic: no requires and no Roblox globals (math.noise is part of Luau),
-- so Lune can test it.

local WorldGen = {}

function WorldGen.bandIndexAt(z: number, config: any): number
	for i, band in config.Bands do
		if z >= band.fromZ and z <= band.toZ then
			return i
		end
	end
	error(`No depth band covers z = {z}`)
end

local function isTutorialOre(x: number, y: number, z: number, config: any): boolean
	for _, cell in config.TutorialOre do
		if cell[1] == x and cell[2] == y and cell[3] == z then
			return true
		end
	end
	return false
end

-- Never returns Air: mined cells are tracked separately.
function WorldGen.cellType(seed: number, x: number, y: number, z: number, config: any): number
	local cabin = config.Cabin
	if
		cabin
		and x >= cabin.minCell[1]
		and x <= cabin.maxCell[1]
		and y >= cabin.minCell[2]
		and y <= cabin.maxCell[2]
		and z >= cabin.minCell[3]
		and z <= cabin.maxCell[3]
	then
		return config.Cells.Cabin -- the Supply Cabin (Logic/Explore)
	end
	if isTutorialOre(x, y, z, config) then
		return config.Cells.Frostcopper
	end

	local band = config.Bands[WorldGen.bandIndexAt(z, config)]
	for i, oreId in config.OreRarityOrder do
		local threshold = band.oreThreshold[oreId]
		if threshold then
			local s = config.Ores[oreId].noiseScale
			local o = (seed % 10007) * 0.618 + i * 101.3
			if math.noise(x / s + o, y / s + o * 0.5, z / s - o) > threshold then
				return config.Ores[oreId].cell
			end
		end
	end
	return band.cell
end

return WorldGen
