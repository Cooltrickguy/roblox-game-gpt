--!strict
-- How hard each block is, and how many swings it takes to break.
--
-- Hardness is the depth band's hardness, plus a bonus if the block holds ore.
-- A better pick deals more damage per swing; a thawed block needs 40% fewer.
--
-- Pure logic: no requires and no Roblox globals, so Lune can test it.

local Mining = {}

local function bandAt(z: number, config: any): any
	for _, band in config.Bands do
		if z >= band.fromZ and z <= band.toZ then
			return band
		end
	end
	error(`No depth band covers z = {z}`)
end

-- The ore's name for an ore cell, or nil for ice and air.
function Mining.oreOf(cellType: number, config: any): string?
	for oreId, ore in config.Ores do
		if ore.cell == cellType then
			return oreId
		end
	end
	return nil
end

export type Aim = {
	distance: number, -- studs from the player to the block
	reach: number, -- studs the player can mine from
	targetSlot: number, -- the claim the block belongs to
	mySlot: number?, -- the player's own claim (nil before they have one)
	isOre: boolean,
	packFull: boolean,
	unbreakable: boolean?, -- the Supply Cabin
}

-- What a swing at the aimed block would do:
--   "ok"        mine it
--   "notYours"  it's in another claim: don't swing
--   "cabin"     it's the Supply Cabin, which can't be mined: don't swing
--   "tooFar"    out of reach: don't swing
--   "fullOre"   it's ore but the pack is full: swing, but the ore is lost
function Mining.aimState(aim: Aim): string
	if aim.mySlot == nil or aim.targetSlot ~= aim.mySlot then
		return "notYours"
	elseif aim.unbreakable then
		return "cabin"
	elseif aim.distance > aim.reach then
		return "tooFar"
	elseif aim.isOre and aim.packFull then
		return "fullOre"
	end
	return "ok"
end

function Mining.hardnessOf(cellType: number, z: number, config: any): number?
	if cellType == config.Cells.Air or cellType == config.Cells.Cabin then
		return nil -- nothing to break, or the unbreakable Supply Cabin
	end
	local hardness = bandAt(z, config).hardness
	local oreId = Mining.oreOf(cellType, config)
	if oreId then
		hardness += config.Ores[oreId].hardnessBonus
	end
	return hardness
end

-- The hardness of plain ice at depth z (Ice Breaker checks it).
function Mining.bandHardness(z: number, config: any): number
	return bandAt(z, config).hardness
end

-- Swings to break a block for a given damage per swing (see Logic/Upgrades.pickDamage).
function Mining.hitsFor(cellType: number, z: number, damage: number, thawed: boolean, config: any): number?
	local hardness = Mining.hardnessOf(cellType, z, config)
	if hardness == nil then
		return nil
	end
	local multiplier = if thawed then config.Mining.thawHitMultiplier else 1
	return math.max(1, math.ceil(hardness / damage * multiplier))
end

function Mining.hitsToBreak(cellType: number, z: number, pickLevel: number, thawed: boolean, config: any): number?
	return Mining.hitsFor(cellType, z, config.Mining.pickDamage[pickLevel], thawed, config)
end

return Mining
