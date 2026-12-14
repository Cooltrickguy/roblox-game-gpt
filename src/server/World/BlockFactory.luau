--!strict
-- Makes the part for one exposed block of a claim. Ice inside a heater's
-- radius is "thawed": it looks like wet dark stone (ore keeps its colour).
-- Supply Cabin blocks are frosted wood, and warm wood once thawed.
-- Ice on the outer face in front of a heater "glows" amber, so the town sees
-- the warm tunnels behind it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Theme = require(ReplicatedStorage.Shared.Theme)
local ClaimGeometry = require(script.Parent.ClaimGeometry)
local Grid = require(ReplicatedStorage.Shared.Logic.Grid)

local BlockFactory = {}

local ICE_CELLS = { [Config.Cells.Snowpack] = true, [Config.Cells.BlueIce] = true, [Config.Cells.DeepIce] = true }

-- The colour and material for a cell type, thawed or glowing or neither.
function BlockFactory.lookOf(cellType: number, thawed: boolean, glow: boolean?): { color: Color3, material: Enum.Material }
	if cellType == Config.Cells.Cabin then
		return if thawed then Theme.World.cabinThawed else Theme.Cells[cellType]
	elseif ICE_CELLS[cellType] then
		if thawed then
			return Theme.World.thawed
		elseif glow then
			return Theme.World.faceGlow
		end
	end
	return Theme.Cells[cellType]
end

-- Re-colours an existing block (when a heater is placed or picked up nearby).
function BlockFactory.restyle(part: BasePart, cellType: number, thawed: boolean, glow: boolean?)
	local look = BlockFactory.lookOf(cellType, thawed, glow)
	part.Color = look.color
	part.Material = look.material
	part:SetAttribute("Thawed", thawed)
end

function BlockFactory.make(claim: any, index: number, cellType: number, thawed: boolean?, glow: boolean?): BasePart
	local x, y, z = Grid.coords(Config.Grid, index)
	local look = BlockFactory.lookOf(cellType, thawed == true, glow)
	local size = Config.Grid.blockSize

	local part = Instance.new("Part")
	part.Name = tostring(index)
	part.Size = Vector3.new(size, size, size)
	part.CFrame = ClaimGeometry.cellCFrame(claim.origin, x, y, z, Config)
	part.Anchored = true
	part.CastShadow = false
	part.CanTouch = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Color = look.color
	part.Material = look.material
	part:SetAttribute("Slot", claim.slot)
	part:SetAttribute("Cell", index)
	part:SetAttribute("CellType", cellType)
	part:SetAttribute("Thawed", thawed == true)
	part.Parent = claim.folder
	return part
end

return BlockFactory
