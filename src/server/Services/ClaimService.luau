--!strict
-- Gives each player a claim: one of the six slots in the glacier ring.
--
-- When a player's data loads they get the first free slot. Their glacier is
-- rebuilt from their seed and the cells they've already mined; only exposed
-- blocks (touching air) get parts. Mined cells are written back to their save
-- before every save, and when they leave the slot is reset for the next player.
--
-- Clients learn who owns what from attributes: the player's ClaimSlot, and the
-- OwnerName on each Workspace.Claims.SlotN folder.
--
-- The Supply Cabin's cells (Logic/Explore) are never mined: an older save that
-- dug through them gets them back. Exposed cabin cells get wooden blocks that
-- look thawed once the cabin is open (ExploreService sets cabinOpen).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Grid = require(ReplicatedStorage.Shared.Logic.Grid)
local MinedCodec = require(ReplicatedStorage.Shared.Logic.MinedCodec)
local WorldGen = require(ReplicatedStorage.Shared.Logic.WorldGen)
local LoopText = require(ReplicatedStorage.Shared.Logic.LoopText)
local Explore = require(ReplicatedStorage.Shared.Logic.Explore)
local DataService = require(script.Parent.DataService)
local ClaimGeometry = require(script.Parent.Parent.World.ClaimGeometry)
local BlockFactory = require(script.Parent.Parent.World.BlockFactory)
local SelfCheck = require(script.Parent.Parent.Dev.SelfCheck)

export type Claim = {
	slot: number,
	owner: Player,
	origin: CFrame,
	seed: number,
	mined: { [number]: true },
	parts: { [number]: BasePart },
	folder: Folder,
	frozenFace: BasePart?,
	characterConnection: RBXScriptConnection?,
	cabinOpen: boolean, -- the Supply Cabin is thawed or searched
}

local ClaimService = {}

local DIMS = Config.Grid
local CELL_COUNT = Grid.count(DIMS)

local claimsByPlayer: { [Player]: Claim } = {}
local claimsBySlot: { [number]: Claim } = {}

function ClaimService.getClaimOf(player: Player): Claim?
	return claimsByPlayer[player]
end

function ClaimService.getClaimBySlot(slot: number): Claim?
	return claimsBySlot[slot]
end

function ClaimService.cellTypeAt(claim: Claim, index: number): number
	if claim.mined[index] then
		return Config.Cells.Air
	end
	local x, y, z = Grid.coords(DIMS, index)
	return WorldGen.cellType(claim.seed, x, y, z, Config)
end

-- Set by HeaterService: whether a cell is inside one of the claim's heaters
-- (thawed), and whether a face cell glows in front of one.
local thawCheck: ((Claim, number) -> boolean)? = nil
local glowCheck: ((Claim, number) -> boolean)? = nil

function ClaimService.setThawCheck(check: (Claim, number) -> boolean)
	thawCheck = check
end

function ClaimService.setGlowCheck(check: (Claim, number) -> boolean)
	glowCheck = check
end

local function isCabinCell(index: number): boolean
	local x, y, z = Grid.coords(DIMS, index)
	return Explore.isCabinCell(x, y, z, Config)
end

function ClaimService.isThawed(claim: Claim, index: number): boolean
	if claim.cabinOpen and isCabinCell(index) then
		return true
	end
	return thawCheck ~= nil and thawCheck(claim, index)
end

function ClaimService.isGlowing(claim: Claim, index: number): boolean
	return glowCheck ~= nil and glowCheck(claim, index)
end

local function makeBlock(claim: Claim, index: number)
	local thawed = ClaimService.isThawed(claim, index)
	local glow = ClaimService.isGlowing(claim, index)
	claim.parts[index] = BlockFactory.make(claim, index, ClaimService.cellTypeAt(claim, index), thawed, glow)
end

-- Re-colours one exposed block to match its thawed and glowing state.
function ClaimService.restyleCell(claim: Claim, index: number)
	local part = claim.parts[index]
	if part then
		BlockFactory.restyle(
			part,
			ClaimService.cellTypeAt(claim, index),
			ClaimService.isThawed(claim, index),
			ClaimService.isGlowing(claim, index)
		)
	end
end

-- Opens (thawed or searched) or closes the Supply Cabin's look.
function ClaimService.setCabinOpen(claim: Claim, open: boolean)
	claim.cabinOpen = open
	for _, index in Explore.cabinCells(DIMS, Config) do
		ClaimService.restyleCell(claim, index)
	end
end

-- Breaks one exposed block and exposes whatever is behind it.
-- Returns the cell type that was there.
function ClaimService.mineCell(claim: Claim, index: number): number
	local part = claim.parts[index]
	if part == nil then
		error(`Cell {index} in slot {claim.slot} has no block to mine`)
	end
	local cellType = ClaimService.cellTypeAt(claim, index)

	claim.mined[index] = true
	claim.parts[index] = nil
	part:Destroy()

	for _, neighbor in Grid.neighborIndices(DIMS, index) do
		if not claim.mined[neighbor] and claim.parts[neighbor] == nil then
			makeBlock(claim, neighbor)
		end
	end
	return cellType
end

-- The occupied claim whose grid contains this position, and the depth (z) there.
function ClaimService.locate(position: Vector3): (Claim?, number?)
	for _, claim in claimsBySlot do
		local x, y, z = ClaimGeometry.worldToCell(claim.origin, position, Config)
		if Grid.inBounds(DIMS, x, y, z) then
			return claim, z
		end
	end
	return nil, nil
end

-- Writes the owner's name on the sign at the edge of a camp (both faces).
local function setCampSign(slot: number, ownerName: string?)
	local slotFolder = Workspace.ClaimSlots:FindFirstChild(`Slot{slot}`)
	local sign = slotFolder and slotFolder:FindFirstChild("CampSign")
	local board = sign and sign:FindFirstChild("Board")
	if board == nil then
		return
	end
	for _, surface in board:GetChildren() do
		local label = surface:FindFirstChild("Owner")
		if label and label:IsA("TextLabel") then
			label.Text = LoopText.campSign(ownerName)
		end
	end
end

local function moveCharacterTo(player: Player, target: CFrame)
	local character = player.Character
	if character and character:FindFirstChild("HumanoidRootPart") then
		character:PivotTo(target)
	end
end

function ClaimService.spawnAtCamp(player: Player)
	local claim = claimsByPlayer[player]
	if claim then
		moveCharacterTo(player, ClaimGeometry.campSpawnCFrame(claim.origin, Config))
	end
end

-- Waits until a new character is in the world, then moves it to camp.
local function onCharacterAdded(player: Player, character: Model)
	task.spawn(function()
		if not character:WaitForChild("HumanoidRootPart", 10) then
			return
		end
		if not character:IsDescendantOf(Workspace) then
			character.AncestryChanged:Wait()
		end
		task.wait() -- let Roblox finish placing the character at the spawn first
		if player.Character == character then
			ClaimService.spawnAtCamp(player)
		end
	end)
end

local function townSpawnCFrame(): CFrame
	local town = Workspace:FindFirstChild("Town")
	local spawn = town and town:FindFirstChild("Spawn")
	if spawn and spawn:IsA("BasePart") then
		return spawn.CFrame + Vector3.new(0, 4, 0)
	end
	return CFrame.new(0, 8, -30)
end

local function firstFreeSlot(): number?
	for slot = 1, Config.World.claimCount do
		if claimsBySlot[slot] == nil then
			return slot
		end
	end
	return nil
end

local function onLoaded(player: Player, data: DataService.PlayerData)
	if data.seed == 0 then
		data.seed = Random.new():NextInteger(1, 2 ^ 31 - 1)
	end

	local slot = firstFreeSlot()
	if slot == nil then
		warn(`[ClaimService] No free claim for {player.Name}`)
		return
	end

	local slotFolder = Workspace.ClaimSlots:FindFirstChild(`Slot{slot}`)
	local frozenFace = slotFolder and slotFolder:FindFirstChild("FrozenFace")
	if frozenFace then
		frozenFace.Parent = nil
	end

	local folder = Instance.new("Folder")
	folder.Name = `Slot{slot}`
	folder:SetAttribute("OwnerName", player.DisplayName)
	folder.Parent = Workspace.Claims
	setCampSign(slot, player.DisplayName)

	local mined = MinedCodec.decode(data.minedBits, CELL_COUNT)
	for _, index in Explore.cabinCells(DIMS, Config) do
		mined[index] = nil -- the cabin is never mined (older saves may have dug through it)
	end

	local claim: Claim = {
		slot = slot,
		owner = player,
		origin = ClaimGeometry.slotOrigin(slot, Config),
		seed = data.seed,
		mined = mined,
		parts = {},
		folder = folder,
		frozenFace = frozenFace :: BasePart?,
		characterConnection = nil,
		cabinOpen = data.cabin == "thawed" or data.cabin == "searched",
	}
	claimsByPlayer[player] = claim
	claimsBySlot[slot] = claim

	for index in Grid.initialExposed(DIMS, claim.mined) do
		makeBlock(claim, index)
	end

	claim.characterConnection = player.CharacterAdded:Connect(function(character)
		onCharacterAdded(player, character)
	end)
	if player.Character then
		onCharacterAdded(player, player.Character)
	end
	player:SetAttribute("ClaimSlot", slot)
end

local function saveMined(player: Player, data: DataService.PlayerData)
	local claim = claimsByPlayer[player]
	if claim then
		data.minedBits = MinedCodec.encode(claim.mined, CELL_COUNT)
	end
end

local function onBeforeRelease(player: Player, data: DataService.PlayerData)
	local claim = claimsByPlayer[player]
	if claim == nil then
		return
	end
	saveMined(player, data)

	-- Anyone visiting this claim goes back to town before it closes up.
	local townCFrame = townSpawnCFrame()
	for _, other in Players:GetPlayers() do
		local character = other.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if other ~= player and root and root:IsA("BasePart") then
			local inClaim = ClaimService.locate(root.Position)
			if inClaim == claim then
				moveCharacterTo(other, townCFrame)
			end
		end
	end

	if claim.characterConnection then
		claim.characterConnection:Disconnect()
	end
	claim.folder:Destroy()
	setCampSign(claim.slot, nil)
	local frozenFace = claim.frozenFace
	if frozenFace then
		frozenFace.Parent = Workspace.ClaimSlots:FindFirstChild(`Slot{claim.slot}`)
	end
	claimsByPlayer[player] = nil
	claimsBySlot[claim.slot] = nil
	player:SetAttribute("ClaimSlot", nil)
end

local function countKeys(set: { [number]: any }): number
	local n = 0
	for _ in set do
		n += 1
	end
	return n
end

local function registerChecks()
	-- Ready once the player has a claim and is standing at their camp.
	SelfCheck.setReadyCondition(function(player)
		local claim = claimsByPlayer[player]
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if claim == nil or root == nil or not root:IsA("BasePart") then
			return false
		end
		local camp = ClaimGeometry.campSpawnCFrame(claim.origin, Config)
		return (root.Position - camp.Position).Magnitude < 8
	end)

	local function claimOf(player: Player): Claim
		local claim = claimsByPlayer[player]
		assert(claim, `{player.Name} has no claim`)
		return claim
	end

	SelfCheck.add("player has a claim", function(player)
		local claim = claimOf(player)
		assert(player:GetAttribute("ClaimSlot") == claim.slot, "ClaimSlot attribute is wrong")
		assert(claim.folder:GetAttribute("OwnerName") == player.DisplayName, "OwnerName attribute is wrong")
	end)

	SelfCheck.add("one part per exposed cell", function(player)
		local claim = claimOf(player)
		local expected = countKeys(Grid.initialExposed(DIMS, claim.mined))
		local tracked = countKeys(claim.parts)
		local inFolder = #claim.folder:GetChildren()
		assert(tracked == expected, `tracking {tracked} parts, expected {expected}`)
		assert(inFolder == expected, `{inFolder} parts in the folder, expected {expected}`)
	end)

	SelfCheck.add("every block has Slot, Cell and CellType", function(player)
		local claim = claimOf(player)
		for index, part in claim.parts do
			assert(part:GetAttribute("Slot") == claim.slot, `block {index} Slot`)
			assert(part:GetAttribute("Cell") == index, `block {index} Cell`)
			assert(part:GetAttribute("CellType") ~= nil, `block {index} CellType`)
		end
	end)

	SelfCheck.add("frozen faces only on free slots", function()
		for slot = 1, Config.World.claimCount do
			local face = Workspace.ClaimSlots[`Slot{slot}`]:FindFirstChild("FrozenFace")
			if claimsBySlot[slot] then
				assert(face == nil, `Slot{slot} is claimed but still has its frozen face`)
			else
				assert(face ~= nil, `Slot{slot} is free but has no frozen face`)
			end
		end
	end)

	SelfCheck.add("mined cells survive a save round trip", function(player)
		local claim = claimOf(player)
		local decoded = MinedCodec.decode(MinedCodec.encode(claim.mined, CELL_COUNT), CELL_COUNT)
		assert(countKeys(decoded) == countKeys(claim.mined), "count changed")
		for index in claim.mined do
			assert(decoded[index], `cell {index} was lost`)
		end
	end)

	SelfCheck.add("your camp's sign shows your name", function(player)
		local claim = claimsByPlayer[player]
		assert(claim, "player has no claim")
		local board = Workspace.ClaimSlots[`Slot{claim.slot}`].CampSign.Board
		for _, surface in board:GetChildren() do
			local label = surface:FindFirstChild("Owner")
			if label and label:IsA("TextLabel") then
				assert(label.Text == LoopText.campSign(player.DisplayName), `sign says {label.Text}`)
			end
		end
	end)

	SelfCheck.add("the Supply Cabin's cells are never mined", function(player)
		local claim = claimOf(player)
		for _, index in Explore.cabinCells(DIMS, Config) do
			assert(not claim.mined[index], `cabin cell {index} is mined`)
			assert(ClaimService.cellTypeAt(claim, index) == Config.Cells.Cabin, `cabin cell {index} isn't a cabin cell`)
		end
	end)

	SelfCheck.add("camp is outside the dig grid", function(player)
		local claim = claimOf(player)
		local camp = ClaimGeometry.campSpawnCFrame(claim.origin, Config)
		local found = ClaimService.locate(camp.Position)
		assert(found == nil, "camp position is inside a claim grid")
	end)
end

function ClaimService.start()
	DataService.onLoaded(onLoaded)
	DataService.onBeforeSave(saveMined)
	DataService.onBeforeRelease(onBeforeRelease)
	registerChecks()
end

return ClaimService
