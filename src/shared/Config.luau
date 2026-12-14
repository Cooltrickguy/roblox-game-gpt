--!strict
-- Every tunable number and string in Hearthfront lives here.
-- Rules: numbers and strings only (colours, materials and sounds go in Theme),
-- and no requires or Roblox globals, so the Lune tests can load this file.

local Config = {}

-- The dig site in front of each claim: a 3D grid of blocks.
-- Coordinates are 0-based: x across (0..width-1), y up (0..height-1),
-- z into the glacier (0..depth-1). Flat index = x + y*width + z*width*height + 1.
Config.Grid = { width = 24, height = 20, depth = 80, blockSize = 6 }

-- Six claims ring the crater town. shellThickness is how thick the rock walls
-- on each side of a claim are: thick enough to seal the gaps between
-- neighbouring claims, and no more than 25 or they'd cut into the next claim.
Config.World = { claimCount = 6, ringApothem = 140, groundRadius = 200, shellThickness = 20 }

-- The camp's warm zone reaches a few blocks into the face and out from it.
Config.Camp = { warmDepthBlocks = 3, warmOutsideBlocks = 5 }

-- Cell types stored in the grid.
Config.Cells = {
	Air = 0,
	Snowpack = 1,
	BlueIce = 2,
	DeepIce = 3,
	Frostcopper = 4,
	Glimmerite = 5,
	Emberstone = 6,
	Cabin = 7, -- the Supply Cabin's cells: wooden blocks that can't be mined
}

Config.OreOrder = { "Frostcopper", "Glimmerite", "Emberstone" } -- display and sell order
Config.OreRarityOrder = { "Emberstone", "Glimmerite", "Frostcopper" } -- generation checks rarest first

Config.Ores = {
	Frostcopper = { cell = 4, price = 5, hardnessBonus = 2, noiseScale = 6 },
	Glimmerite = { cell = 5, price = 20, hardnessBonus = 2, noiseScale = 5 },
	Emberstone = { cell = 6, price = 60, hardnessBonus = 2, noiseScale = 4 },
}

-- Depth bands, front to back. oreThreshold: higher = rarer;
-- an ore missing from a band never appears in that band.
-- Thresholds were calibrated over 21 seeds so each band lands near the middle of
-- its designed ore range (see tests/worldgen.spec.luau).
Config.Bands = {
	{
		name = "Snowpack",
		fromZ = 0,
		toZ = 24,
		cell = 1,
		hardness = 3,
		drain = 1.0,
		oreThreshold = { Frostcopper = 0.379, Glimmerite = 0.547, Emberstone = 0.651 },
	},
	{
		name = "Blue Ice",
		fromZ = 25,
		toZ = 49,
		cell = 2,
		hardness = 6,
		drain = 1.6,
		oreThreshold = { Glimmerite = 0.369, Emberstone = 0.499 },
	},
	{
		name = "Deep Ice",
		fromZ = 50,
		toZ = 79,
		cell = 3,
		hardness = 10,
		drain = 2.5,
		oreThreshold = { Glimmerite = 0.356, Emberstone = 0.368 },
	},
}

-- Guaranteed Frostcopper right at the face, so the first swings pay off.
Config.TutorialOre = { { 11, 0, 0 }, { 12, 0, 0 }, { 11, 1, 1 }, { 12, 1, 1 }, { 10, 0, 2 }, { 13, 0, 2 } }

Config.Mining = {
	swingInterval = 0.375, -- seconds between swings (about 2.7 a second)
	reachBlocks = 3,
	reachToleranceStuds = 4,
	-- By pick level (x1.5 when swings slowed to 0.375 s). Levels 2 and 4 were
	-- nudged (2.25 to 2.5, 4.5 to 5) so every level saves swings where newer
	-- players mine (owner's call, progression pass).
	pickDamage = { 1.5, 2.5, 3, 5, 6 },
	iceBreaker = { damageMultiplier = 1.5, minHardness = 6 }, -- Pick fork: more damage in Blue and Deep Ice
	thawHitMultiplier = 0.6, -- thawed blocks need 40% fewer hits
	crackShrink = 0.15, -- how much a block shrinks as it cracks
	touchHoldSeconds = 0.15, -- phone: hold this long to mine
	touchDragPixels = 10, -- phone: move further than this and it's a camera drag
}

Config.Warmth = {
	max = 100,
	baseDrainPerSecond = 2,
	refillPerSecond = 20,
	warningFraction = 0.25,
	blackoutLoseFraction = 0.5,
	tickSeconds = 0.25,
	coatReductionPerLevel = 0.12,
	thickCoatDrainMultiplier = 0.75, -- Coat fork: Thick Coat drains a further 25% slower
	secondWindRefill = 30, -- Coat fork: once per trip, warmth refills this much instead of hitting zero
}

Config.Pack = {
	baseCapacity = 20, -- the same as capacityByLevel[1]
	capacityByLevel = { 20, 30, 45, 65, 90 }, -- by Pack level
	bigPackMultiplier = 1.5, -- Pack fork: Big Pack holds 50% more (rounded down)
	oreSenseRadiusBlocks = 3, -- Pack fork: Ore Sense shows hidden ore this close
	oreSenseSeconds = 0.5, -- how often Ore Sense looks again
}

-- Each camp's Forge smelts ore into bars, one at a time, while its owner is in
-- the server. The Great Hearth buys bars (at Config.Ores prices), not raw ore.
-- The Forge track at the Workbench makes it faster and roomier.
Config.Forge = {
	secondsPerOreByLevel = { 2, 1.6, 1.3, 1, 0.75 }, -- by Forge level
	capacityByLevel = { 40, 60, 90, 130, 180 }, -- ore waiting to smelt (two full packs), by Forge level
	tickSeconds = 0.5,
}

-- The Workbench at each camp. Every track starts at level 1; costs[n] buys
-- level n + 1. At forkLevel a track (except the Forge) forks into a choice of
-- two, which can be swapped for free.
Config.Upgrades = {
	maxLevel = 5,
	costs = { 50, 150, 400, 1000 },
	forkLevel = 3,
	workbenchReach = 16, -- studs: you buy at your own Workbench
	tracks = { "Pick", "Pack", "Coat", "Forge" }, -- display order
	-- The suggested goal is the cheapest next level; ties go in this order
	-- (Coat before Pack: early trips end in the cold before the pack fills).
	goalOrder = { "Pick", "Coat", "Pack", "Forge" },
	forks = {
		Pick = { "WideSwing", "IceBreaker" },
		Pack = { "BigPack", "OreSense" },
		Coat = { "ThickCoat", "SecondWind" },
	},
}

-- The Supply Cabin: a frozen landmark in every claim at the same spot, straight
-- in from the camp at the end of Snowpack. Its cells (a box, inclusive, in
-- x, y, z) can't be mined. A heater's warmth reaching it thaws it; searching
-- it pays rewardCoins and opens upgrade levels unlocksFromLevel and up.
Config.Cabin = {
	minCell = { 10, 0, 20 },
	maxCell = { 13, 2, 22 },
	rewardCoins = 250,
	unlocksFromLevel = 4,
	hintDepth = 10, -- from this depth (or when the goal needs it) the HUD marks the cabin
	promptReach = 18, -- studs from the cabin's centre: reaches every side
}

-- The first time you reach each deeper band you get a free heater (carried),
-- or these coins if you're already at the heater limit.
Config.Milestones = { limitCoins = 150 }

-- Roblox badge ids. The owner makes the badges in the Creator Hub and pastes
-- the ids here; 0 means "not made yet" and nothing is awarded.
Config.Badges = { firstHeater = 0, cabin = 0, blueIce = 0, deepIce = 0 }

-- Placeable heaters. Each warms and thaws a ball of radiusBlocks around it.
-- The first one is free; picked-up heaters are carried and placed again free.
Config.Heaters = {
	costCoins = 150,
	costBars = { Emberstone = 3 },
	radiusBlocks = 5,
	limit = 8, -- per claim, placed plus carried
	reachBlocks = 1, -- picking one up: within this many blocks
}

Config.Data = { storeName = "Hearthfront_Players_v1" }

return Config
