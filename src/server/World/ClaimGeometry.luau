--!strict
-- Where each claim sits in the world, and conversion between grid cells and
-- world positions.
--
-- The six claims ring the town. Each claim's "origin" is the centre of the
-- bottom edge of its outer face, with LookVector pointing into the wall. In the
-- origin's local space, +X is the claim's width, +Y is up and -Z is into the wall.

local ClaimGeometry = {}

function ClaimGeometry.slotOrigin(slot: number, config: any): CFrame
	local angle = (slot - 1) * 2 * math.pi / config.World.claimCount
	local dir = Vector3.new(math.sin(angle), 0, math.cos(angle))
	local pos = dir * config.World.ringApothem
	return CFrame.lookAt(pos, pos + dir)
end

-- The centre of cell (x, y, z).
function ClaimGeometry.cellCFrame(origin: CFrame, x: number, y: number, z: number, config: any): CFrame
	local g = config.Grid
	local b = g.blockSize
	return origin * CFrame.new((x - g.width / 2 + 0.5) * b, (y + 0.5) * b, -(z + 0.5) * b)
end

-- Which cell a world position falls in. May be out of bounds: check with Grid.inBounds.
function ClaimGeometry.worldToCell(origin: CFrame, position: Vector3, config: any): (number, number, number)
	local g = config.Grid
	local b = g.blockSize
	local rel = origin:PointToObjectSpace(position)
	return math.floor(rel.X / b + g.width / 2), math.floor(rel.Y / b), math.floor(-rel.Z / b)
end

-- Where a player appears at their camp: 2 blocks out from the face, facing the
-- wall, close enough that the nearest face blocks are within mining reach.
local CAMP_SPAWN_BLOCKS_OUT = 2

function ClaimGeometry.campSpawnCFrame(origin: CFrame, config: any): CFrame
	local pos = origin:PointToWorldSpace(Vector3.new(0, 3, CAMP_SPAWN_BLOCKS_OUT * config.Grid.blockSize))
	return CFrame.lookAt(pos, pos + origin.LookVector)
end

-- Where each camp's Forge stands: on the ground, 4 blocks left of centre and
-- 3 blocks out from the face, with its mouth (LookVector) turned toward the
-- middle of the camp so a player at the camp spawn sees the glow.
local FORGE_OFFSET = Vector3.new(-4, 0, 3) -- in blocks, origin space

function ClaimGeometry.forgeCFrame(origin: CFrame, config: any): CFrame
	local b = config.Grid.blockSize
	return origin * CFrame.new(FORGE_OFFSET * b) * CFrame.Angles(0, -math.pi / 2, 0)
end

-- The Workbench mirrors the Forge on the right of the camp, facing the middle.
local WORKBENCH_OFFSET = Vector3.new(4, 0, 3) -- in blocks, origin space

function ClaimGeometry.workbenchCFrame(origin: CFrame, config: any): CFrame
	local b = config.Grid.blockSize
	return origin * CFrame.new(WORKBENCH_OFFSET * b) * CFrame.Angles(0, math.pi / 2, 0)
end

return ClaimGeometry
