--!strict
-- Makes the part for one exposed block of a claim.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Theme = require(ReplicatedStorage.Shared.Theme)
local ClaimGeometry = require(script.Parent.ClaimGeometry)
local Grid = require(ReplicatedStorage.Shared.Logic.Grid)

local BlockFactory = {}

function BlockFactory.make(claim: any, index: number, cellType: number): BasePart
	local x, y, z = Grid.coords(Config.Grid, index)
	local look = Theme.Cells[cellType]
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
	part.Parent = claim.folder
	return part
end

return BlockFactory
